package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.preferences.sources.SourceEntry;
import org.openstreetmap.josm.gui.mappaint.MapPaintStyles;
import org.openstreetmap.josm.gui.mappaint.StyleSource;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.Logging;

import javax.swing.SwingUtilities;
import java.io.BufferedReader;
import java.io.File;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.regex.Pattern;

public final class CnefeMapCssManager {

    private static final String RESOURCE_DIR = "/mapcss_files/";
    private static final String INDEX_RESOURCE = RESOURCE_DIR + "index.list";

    private CnefeMapCssManager() {
    }

    public static void installDefaultStyles() {
        try {
            var fileNames = readBundledIndex();
            if (fileNames.isEmpty()) {
                return;
            }

            File userDataDir = Config.getDirs().getUserDataDirectory(true);
            Path targetDir = userDataDir.toPath().resolve("cnefe").resolve("mapcss");
            Files.createDirectories(targetDir);

            var toRegister = new ArrayList();

            for (var item : fileNames) {
                String fileName = String.valueOf(item);
                try (InputStream in = CnefeMapCssManager.class.getResourceAsStream(RESOURCE_DIR + fileName)) {
                    if (in == null) {
                        continue;
                    }
                    Path destFile = targetDir.resolve(fileName);
                    Files.copy(in, destFile, StandardCopyOption.REPLACE_EXISTING);

                    String urlPath = destFile.toAbsolutePath().toString();
                    String title = extractMapCssTitle(destFile, fileName);

                    SourceEntry entry = new org.openstreetmap.josm.data.preferences.sources.SourceEntry(org.openstreetmap.josm.data.preferences.sources.SourceType.MAP_PAINT_STYLE, urlPath, null, title, false);
                    entry.title = title;
                    entry.active = false;
                    toRegister.add(entry);
                }
            }

            if (!toRegister.isEmpty()) {
                SwingUtilities.invokeLater(() -> registerInJosm(toRegister));
            }
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao registrar estilos MapCSS embutidos: " + t.getMessage());
        }
    }

    private static void registerInJosm(ArrayList entriesToAdd) {
        try {
            var existingSources = MapPaintStyles.getStyles().getStyleSources();
            boolean addedAny = false;

            for (var obj : entriesToAdd) {
                SourceEntry candidate = (SourceEntry) obj;
                boolean exists = false;
                for (StyleSource src : existingSources) {
                    if (src != null && src.url != null) {
                        String name = new File(candidate.url).getName();
                        if (src.url.equals(candidate.url)
                                || src.url.endsWith("/" + name)
                                || src.url.endsWith("\\" + name)) {
                            exists = true;
                            break;
                        }
                    }
                }
                if (!exists) {
                    StyleSource added = MapPaintStyles.addStyle(candidate);
                    if (added != null) {
                        added.active = false;
                    }
                    addedAny = true;
                }
            }

            if (addedAny) {
                MapPaintStyles.fireMapPaintStylesUpdated();
            }
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao adicionar SourceEntry no MapPaintStyles: " + t.getMessage());
        }
    }

    private static ArrayList readBundledIndex() {
        var result = new ArrayList();
        try (InputStream in = CnefeMapCssManager.class.getResourceAsStream(INDEX_RESOURCE)) {
            if (in == null) {
                return result;
            }
            try (BufferedReader br = new BufferedReader(new InputStreamReader(in, StandardCharsets.UTF_8))) {
                String line;
                while ((line = br.readLine()) != null) {
                    String trimmed = line.trim();
                    if (!trimmed.isEmpty() && trimmed.endsWith(".mapcss")) {
                        result.add(trimmed);
                    }
                }
            }
        } catch (Throwable ignored) {
        }
        return result;
    }

    private static String extractMapCssTitle(Path file, String fallbackFileName) {
        try {
            String content = Files.readString(file, StandardCharsets.UTF_8);
            var matcher = Pattern.compile("\\btitle\\s*:\\s*\"([^\"]+)\"").matcher(content);
            if (matcher.find()) {
                String found = matcher.group(1);
                if (found != null && !found.isBlank()) {
                    return found.trim();
                }
            }
        } catch (Throwable ignored) {
        }
        String base = fallbackFileName.replaceFirst("\\.mapcss$", "").replace('_', ' ').replace('-', ' ');
        return "CNEFE - " + base;
    }
}
