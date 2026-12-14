package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.ImageProvider;

import javax.swing.SwingUtilities;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.Arrays;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicBoolean;

public final class CnefeAutoUpdater {

    public static final String PREF_AUTO_UPDATE = "plugins.cnefe.auto.update";
    public static final String DEFAULT_DOWNLOAD_URL =
          "https://raw.githubusercontent.com/santamariense/ibgecnefe2022toosm/refs/heads/main/other_tools/josm_plugins/cnefe-2022/dist/cnefe.jar";    
    //    "https://nuvem.umbraosm.com.br/public.php/dav/files/wRaAcA6cmwETDxX";
    public static final String TARGET_JAR_NAME = "cnefe.jar";

    private static final AtomicBoolean RUNNING = new AtomicBoolean(false);

    private CnefeAutoUpdater() {
    }

    public static boolean isAutoUpdateEnabled() {
        return Config.getPref().getBoolean(PREF_AUTO_UPDATE, true);
    }

    /**
     * Aplica qualquer atualização já baixada antes de o plugin iniciar.
     */
    public static void applyPendingUpdateOnStartup() {
        Path pluginDir = resolvePluginDirectory();
        if (pluginDir == null || !Files.isDirectory(pluginDir)) {
            return;
        }
        Path pendingJar = pluginDir.resolve(TARGET_JAR_NAME + ".pending");
        Path currentJar = pluginDir.resolve(TARGET_JAR_NAME);

        if (Files.isRegularFile(pendingJar)) {
            try {
                if (isValidJarFile(pendingJar)) {
                    Files.move(pendingJar, currentJar, StandardCopyOption.REPLACE_EXISTING);
                } else {
                    Files.deleteIfExists(pendingJar);
                }
            } catch (IOException ignored) {
            }
        }
    }

    public static void checkForUpdatesAsync(boolean manualTrigger) {
        if (!manualTrigger && !isAutoUpdateEnabled()) {
            return;
        }
        if (!RUNNING.compareAndSet(false, true)) {
            if (manualTrigger) {
                notifyUser("Já existe uma verificação de atualização em andamento.");
            }
            return;
        }

        Thread worker = new Thread(() -> {
            try {
                runUpdateCheck(manualTrigger);
            } finally {
                RUNNING.set(false);
            }
        }, "cnefe-auto-updater");
        worker.setDaemon(true);
        worker.start();
    }

    private static void runUpdateCheck(boolean manualTrigger) {
        Path pluginDir = resolvePluginDirectory();
        if (pluginDir == null) {
            if (manualTrigger) {
                notifyUser("Não foi possível localizar a pasta de plugins do JOSM.");
            }
            return;
        }

        try {
            Files.createDirectories(pluginDir);
        } catch (IOException e) {
            if (manualTrigger) {
                notifyUser("Sem permissão para escrever na pasta de plugins: " + pluginDir);
            }
            return;
        }

        Path currentJar = pluginDir.resolve(TARGET_JAR_NAME);
        Path pendingJar = pluginDir.resolve(TARGET_JAR_NAME + ".pending");
        Path tempFile = null;

        try {
            tempFile = Files.createTempFile("cnefe-update-", ".jar");
            boolean downloaded = downloadJarWithFallback(DEFAULT_DOWNLOAD_URL, tempFile);

            if (!downloaded || !isValidJarFile(tempFile)) {
                if (manualTrigger) {
                    notifyUser("Não foi possível baixar um arquivo .jar válido do servidor.");
                }
                return;
            }

            byte[] remoteHash = sha256(tempFile);
            byte[] currentHash = Files.isRegularFile(currentJar) ? sha256(currentJar) : null;
            byte[] pendingHash = Files.isRegularFile(pendingJar) ? sha256(pendingJar) : null;

            if (currentHash != null && Arrays.equals(remoteHash, currentHash)) {
                Files.deleteIfExists(pendingJar);
                if (manualTrigger) {
                    notifyUser("O plugin CNEFE 2022 já está na versão mais recente.");
                }
                return;
            }

            if (pendingHash != null && Arrays.equals(remoteHash, pendingHash)) {
                if (manualTrigger) {
                    notifyUser("Atualização já baixada. Reinicie o JOSM para aplicar.");
                }
                return;
            }

            Files.move(tempFile, pendingJar, StandardCopyOption.REPLACE_EXISTING);

            // Tenta aplicar imediatamente se o arquivo atual não estiver bloqueado;
            // em quase todos os casos, reiniciar o JOSM ativa o novo .jar no ClassLoader.
            try {
                Files.move(pendingJar, currentJar, StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException ignored) {
                // Mantém .pending para applyPendingUpdateOnStartup() na próxima abertura
            }

            notifyUser("Nova versão do CNEFE 2022 baixada! <b>Reinicie o JOSM</b> para ativar.");
        } catch (Exception ex) {
            if (manualTrigger) {
                notifyUser("Erro ao verificar atualização: " + ex.getMessage());
            }
        } finally {
            if (tempFile != null) {
                try {
                    Files.deleteIfExists(tempFile);
                } catch (IOException ignored) {
                }
            }
        }
    }

    private static boolean downloadJarWithFallback(String baseUrl, Path dest) {
        if (tryDownload(baseUrl, dest)) {
            return true;
        }
        String trimmed = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        return tryDownload(trimmed + "/download", dest);
    }

    private static boolean tryDownload(String url, Path dest) {
        try {
            HttpClient client = HttpClient.newBuilder()
                .followRedirects(HttpClient.Redirect.NORMAL)
                .connectTimeout(Duration.ofSeconds(15))
                .build();

            HttpRequest request = HttpRequest.newBuilder(URI.create(url))
                .timeout(Duration.ofSeconds(45))
                .GET()
                .build();

            HttpResponse<Path> response = client.send(request, HttpResponse.BodyHandlers.ofFile(dest));
            int status = response.statusCode();
            if (status < 200 || status >= 300 || !Files.isRegularFile(dest) || Files.size(dest) < 1024) {
                return false;
            }

            byte[] head = new byte[Math.min(256, (int) Files.size(dest))];
            try (InputStream in = Files.newInputStream(dest)) {
                int read = in.read(head);
                if (read > 0) {
                    String prefix = new String(head, 0, read, StandardCharsets.UTF_8).toLowerCase(Locale.ROOT);
                    if (prefix.contains("<!doctype html") || prefix.contains("<html")) {
                        return false;
                    }
                }
            }
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private static boolean isValidJarFile(Path file) {
        try {
            if (!Files.isRegularFile(file) || Files.size(file) < 4) {
                return false;
            }
            byte[] magic = new byte[4];
            try (InputStream in = Files.newInputStream(file)) {
                if (in.read(magic) != 4) {
                    return false;
                }
            }
            // ZIP/JAR magic bytes: PK\x03\x04
            return magic[0] == 'P' && magic[1] == 'K' && magic[2] == 0x03 && magic[3] == 0x04;
        } catch (IOException e) {
            return false;
        }
    }

    private static byte[] sha256(Path file) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-256");
        byte[] buf = new byte[8192];
        try (InputStream in = Files.newInputStream(file)) {
            int r;
            while ((r = in.read(buf)) != -1) {
                md.update(buf, 0, r);
            }
        }
        return md.digest();
    }

    public static Path resolvePluginDirectory() {
        String home = System.getProperty("user.home");
        if (home == null || home.isBlank()) {
            return null;
        }
        Path homePath = Paths.get(home);

        String xdgData = System.getenv("XDG_DATA_HOME");
        Path xdgPlugins = (xdgData != null && !xdgData.isBlank())
            ? Paths.get(xdgData).resolve("JOSM").resolve("plugins")
            : homePath.resolve(".local").resolve("share").resolve("JOSM").resolve("plugins");

        Path legacyPlugins = homePath.resolve(".josm").resolve("plugins");

        // Se o próprio .jar já estiver em alguma pasta de plugins, prioriza ela
        try {
            URI uri = CnefeAutoUpdater.class.getProtectionDomain().getCodeSource().getLocation().toURI();
            Path codePath = Paths.get(uri);
            if (Files.isRegularFile(codePath) && codePath.getParent() != null) {
                Path parent = codePath.getParent();
                if (parent.getFileName() != null && "plugins".equalsIgnoreCase(parent.getFileName().toString())) {
                    return parent;
                }
            }
        } catch (Exception ignored) {
        }

        if (Files.isDirectory(xdgPlugins)) {
            return xdgPlugins;
        }
        if (Files.isDirectory(legacyPlugins)) {
            return legacyPlugins;
        }
        return xdgPlugins;
    }

    private static void notifyUser(String htmlBody) {
        SwingUtilities.invokeLater(() -> {
            if (MainApplication.getMainFrame() != null) {
                Notification n = new Notification("<b>CNEFE 2022</b><br>" + htmlBody)
                    .setDuration(6000);
                try {
                    var icon = ImageProvider.get("info.small");
                    if (icon != null) {
                        n.setIcon(icon);
                    }
                } catch (Throwable ignored) {
                }
                n.show();
            }
        });
    }
}
