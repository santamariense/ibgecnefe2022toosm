package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.io.OsmApi;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.ImageProvider;

import javax.swing.SwingUtilities;
import java.io.InputStream;
import java.lang.reflect.Method;
import java.net.Authenticator;
import java.net.HttpURLConnection;
import java.net.InetAddress;
import java.net.PasswordAuthentication;
import java.net.URI;
import java.net.URL;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public final class CnefeMvtTokenSync {

    public static final String PREF_MVT_AUTO_SYNC = "plugins.cnefe.mvt.auto_sync";
    public static final String DEFAULT_API_URL = "https://cnefe.mapaslivre.com.br/faces_mvt_token_api.php";

    private static final long STARTUP_DELAY_MS = 1500L;
    private static final AtomicBoolean RUNNING = new AtomicBoolean(false);
    private static volatile String cachedVerifiedUid = "";

    private CnefeMvtTokenSync() {
    }

    public static boolean isAutoSyncEnabled() {
        return Config.getPref().getBoolean(PREF_MVT_AUTO_SYNC, true);
    }

    public static String getCachedUid() {
        return cachedVerifiedUid;
    }

    /**
     * Tenta resolver o UID numérico autenticado do usuário no JOSM em cascata:
     * 1) UserIdentityManager em memória
     * 2) Assinatura nativa do OsmApi (OAuth 1.0a antigo, OAuth 2.0 e Basic gerenciados pelo núcleo)
     * 3) Tokens OAuth 2.0 nas preferências do JOSM
     * 4) CredentialsManager / CredentialManager (usado pelo JOSM e pelo plugin account_manager)
     * 5) Authenticator padrão da JVM / JOSM
     * 6) Preferências legadas (osm-server.username / osm-server.password)
     */
    public static String resolveAuthenticatedUserId() {
        // Etapa 1: UserIdentityManager em memória
        String uimId = readUidFromUserIdentityManager();
        if (!uimId.isBlank()) {
            cachedVerifiedUid = uimId;
            return cachedVerifiedUid;
        }

        if (!cachedVerifiedUid.isBlank()) {
            return cachedVerifiedUid;
        }

        String baseUrl = getOsmApiBaseUrl();

        // Etapa 2: Assinatura nativa do OsmApi (cobre OAuth 1.0a antigo e OAuth 2.0 interno)
        String uidFromOsmApiSign = fetchUidUsingOsmApiSigner(baseUrl);
        if (!uidFromOsmApiSign.isBlank()) {
            cachedVerifiedUid = uidFromOsmApiSign;
            return cachedVerifiedUid;
        }

        // Etapas 3 a 6: Lista ordenada de cabeçalhos Authorization candidatos
        for (String authHeader : collectCandidateAuthHeaders(baseUrl)) {
            String uid = fetchUidWithAuthHeader(baseUrl, authHeader);
            if (!uid.isBlank()) {
                cachedVerifiedUid = uid;
                return cachedVerifiedUid;
            }
        }

        return "";
    }

    private static String getOsmApiBaseUrl() {
        String baseUrl = "https://api.openstreetmap.org/api/0.6/";
        try {
            OsmApi api = OsmApi.getOsmApi();
            if (api != null && api.getBaseUrl() != null && !api.getBaseUrl().isBlank()) {
                baseUrl = api.getBaseUrl().trim();
            }
        } catch (Throwable ignored) {
        }
        if (!baseUrl.endsWith("/")) {
            baseUrl += "/";
        }
        return baseUrl;
    }

    private static Class<?> findUserIdentityManagerClass() {
        String[] candidates = {
            "org.openstreetmap.josm.data.UserIdentityManager",
            "org.openstreetmap.josm.gui.io.UserIdentityManager",
            "org.openstreetmap.josm.data.osm.UserIdentityManager"
        };
        for (String clsName : candidates) {
            try {
                return Class.forName(clsName);
            } catch (Throwable ignored) {
            }
        }
        return null;
    }

    private static String readUidFromUserIdentityManager() {
        try {
            Class<?> mgrClass = findUserIdentityManagerClass();
            if (mgrClass == null) {
                return "";
            }
            Object mgr = mgrClass.getMethod("getInstance").invoke(null);
            if (mgr == null) {
                return "";
            }
            Object identifiedObj = mgrClass.getMethod("isFullyIdentified").invoke(mgr);
            if (identifiedObj instanceof Boolean && !((Boolean) identifiedObj)) {
                return "";
            }
            Object idObj = mgrClass.getMethod("getUserId").invoke(mgr);
            if (idObj instanceof Number) {
                long id = ((Number) idObj).longValue();
                if (id > 0) {
                    return Long.toString(id);
                }
            }
        } catch (Throwable ignored) {
        }
        return "";
    }

    private static void updateUserIdentityManager(String displayName, long uid) {
        try {
            Class<?> mgrClass = findUserIdentityManagerClass();
            if (mgrClass == null) {
                return;
            }
            Object mgr = mgrClass.getMethod("getInstance").invoke(null);
            if (mgr == null) {
                return;
            }
            Method setIdentified = mgrClass.getMethod("setFullyIdentified", String.class, long.class);
            setIdentified.invoke(mgr, displayName, uid);
        } catch (Throwable ignored) {
        }
    }

    /**
     * Etapa 2: Pede ao próprio OsmApi para assinar a conexão (suporta OAuth 1.0a antigo e OAuth 2.0).
     */
    private static String fetchUidUsingOsmApiSigner(String baseUrl) {
        try {
            OsmApi api = OsmApi.getOsmApi();
            if (api == null) {
                return "";
            }

            URL detailsUrl = new URL(baseUrl + "user/details");
            HttpURLConnection conn = (HttpURLConnection) detailsUrl.openConnection();
            conn.setRequestMethod("GET");
            conn.setConnectTimeout(10000);
            conn.setReadTimeout(15000);
            conn.setRequestProperty("User-Agent", "JOSM-CNEFE2022-Plugin");

            boolean signed = false;
            for (Method m : OsmApi.class.getDeclaredMethods()) {
                if (m.getParameterCount() != 1 || !HttpURLConnection.class.isAssignableFrom(m.getParameterTypes()[0])) {
                    continue;
                }
                String nameLower = m.getName().toLowerCase(Locale.ROOT);
                if (!nameLower.contains("auth") && !nameLower.contains("sign") && !nameLower.contains("prepare")) {
                    continue;
                }
                try {
                    m.setAccessible(true);
                    m.invoke(api, conn);
                    if (conn.getRequestProperty("Authorization") != null) {
                        signed = true;
                        break;
                    }
                } catch (Throwable ignored) {
                }
            }

            if (!signed) {
                return "";
            }

            return executeAndParseUserDetails(conn);
        } catch (Throwable ignored) {
            return "";
        }
    }

    /**
     * Etapas 3 a 6: Coleta todos os possíveis headers Authorization sem duplicar.
     */
    private static List<String> collectCandidateAuthHeaders(String baseUrl) {
        Set<String> headers = new LinkedHashSet<>();

        // Etapa 3: Preferências de OAuth 2.0 do JOSM
        String[] oauth2Keys = {
            "osm-oauth2.access-token",
            "oauth.access-token",
            "osm-server.oauth2.access-token",
            "oauth2.access-token"
        };
        for (String key : oauth2Keys) {
            String token = Config.getPref().get(key, "").trim();
            if (!token.isEmpty()) {
                headers.add("Bearer " + token);
            }
        }

        // Etapa 4: CredentialsManager / CredentialManager (usado pelo JOSM e pelo plugin account_manager)
        addCredentialsManagerHeaders(headers, baseUrl);

        // Etapa 5: Authenticator padrão da JVM / JOSM
        addJvmAuthenticatorHeaders(headers, baseUrl);

        // Etapa 6: Preferências legadas (osm-server.username + osm-server.password)
        String prefUser = Config.getPref().get("osm-server.username", "").trim();
        String prefPass = Config.getPref().get("osm-server.password", "").trim();
        if (!prefUser.isEmpty() && !prefPass.isEmpty()) {
            headers.add(toBasicHeader(prefUser, prefPass));
        }

        return new ArrayList<>(headers);
    }

    private static void addCredentialsManagerHeaders(Set<String> headers, String baseUrl) {
        String host = "api.openstreetmap.org";
        try {
            URI uri = URI.create(baseUrl);
            if (uri.getHost() != null && !uri.getHost().isBlank()) {
                host = uri.getHost();
            }
        } catch (Throwable ignored) {
        }

        String[] managerClasses = {
            "org.openstreetmap.josm.io.auth.CredentialsManager",
            "org.openstreetmap.josm.io.auth.CredentialManager"
        };
        String[] lookupTargets = {
            baseUrl,
            "https://" + host + "/api/0.6/",
            "https://" + host,
            host,
            "oauth",
            "oauth2",
            "openstreetmap"
        };

        for (String clsName : managerClasses) {
            try {
                Class<?> cmClass = Class.forName(clsName);
                Object cm = cmClass.getMethod("getInstance").invoke(null);
                if (cm == null) {
                    continue;
                }

                try {
                    Method getCredsStr = cmClass.getMethod("getCredentials", String.class);
                    for (String target : lookupTargets) {
                        Object paObj = getCredsStr.invoke(cm, target);
                        if (paObj instanceof PasswordAuthentication) {
                            addPasswordAuthHeaders(headers, (PasswordAuthentication) paObj);
                        }
                    }
                } catch (Throwable ignored) {
                }

                try {
                    Method getCredsReq = cmClass.getMethod("getCredentials", Authenticator.RequestorType.class, String.class);
                    for (String target : lookupTargets) {
                        Object paObj = getCredsReq.invoke(cm, Authenticator.RequestorType.SERVER, target);
                        if (paObj instanceof PasswordAuthentication) {
                            addPasswordAuthHeaders(headers, (PasswordAuthentication) paObj);
                        }
                    }
                } catch (Throwable ignored) {
                }
            } catch (Throwable ignored) {
            }
        }
    }

    private static void addJvmAuthenticatorHeaders(Set<String> headers, String baseUrl) {
        try {
            URL url = new URL(baseUrl + "user/details");
            String host = url.getHost();
            int port = url.getPort() != -1 ? url.getPort() : 443;
            InetAddress addr = null;
            try {
                addr = InetAddress.getByName(host);
            } catch (Throwable ignored) {
            }

            PasswordAuthentication pa = Authenticator.requestPasswordAuthentication(
                host,
                addr,
                port,
                url.getProtocol(),
                "OpenStreetMap",
                "Basic",
                url,
                Authenticator.RequestorType.SERVER
            );
            if (pa != null) {
                addPasswordAuthHeaders(headers, pa);
            }
        } catch (Throwable ignored) {
        }
    }

    private static void addPasswordAuthHeaders(Set<String> headers, PasswordAuthentication pa) {
        String user = pa.getUserName() != null ? pa.getUserName().trim() : "";
        String pass = pa.getPassword() != null ? new String(pa.getPassword()).trim() : "";
        if (pass.isEmpty()) {
            return;
        }
        if (user.isEmpty() || "oauth".equalsIgnoreCase(user) || "oauth2".equalsIgnoreCase(user)) {
            headers.add("Bearer " + pass);
        } else {
            headers.add(toBasicHeader(user, pass));
            headers.add("Bearer " + pass);
        }
    }

    private static String toBasicHeader(String user, String pass) {
        String encoded = Base64.getEncoder().encodeToString((user + ":" + pass).getBytes(StandardCharsets.UTF_8));
        return "Basic " + encoded;
    }

    private static String fetchUidWithAuthHeader(String baseUrl, String authHeader) {
        try {
            URL detailsUrl = new URL(baseUrl + "user/details");
            HttpURLConnection conn = (HttpURLConnection) detailsUrl.openConnection();
            conn.setRequestMethod("GET");
            conn.setConnectTimeout(10000);
            conn.setReadTimeout(15000);
            conn.setRequestProperty("User-Agent", "JOSM-CNEFE2022-Plugin");
            conn.setRequestProperty("Authorization", authHeader);
            return executeAndParseUserDetails(conn);
        } catch (Throwable ignored) {
            return "";
        }
    }

    private static String executeAndParseUserDetails(HttpURLConnection conn) throws Exception {
        int code = conn.getResponseCode();
        if (code < 200 || code >= 300) {
            return "";
        }

        String xml;
        try (InputStream in = conn.getInputStream()) {
            xml = new String(in.readAllBytes(), StandardCharsets.UTF_8);
        }

        Matcher idMatcher = Pattern.compile("<user\\b[^>]*\\bid\\s*=\\s*\"(\\d+)\"").matcher(xml);
        if (idMatcher.find()) {
            String uid = idMatcher.group(1);
            Matcher nameMatcher = Pattern.compile("<user\\b[^>]*\\bdisplay_name\\s*=\\s*\"([^\"]+)\"").matcher(xml);
            if (nameMatcher.find()) {
                updateUserIdentityManager(nameMatcher.group(1), Long.parseLong(uid));
            }
            return uid;
        }
        return "";
    }

    public static void syncAsync(boolean manualTrigger) {
        if (!manualTrigger && !isAutoSyncEnabled()) {
            return;
        }
        if (!RUNNING.compareAndSet(false, true)) {
            if (manualTrigger) {
                notifyUser("Já existe uma sincronização de token MVT em andamento.");
            }
            return;
        }

        Thread worker = new Thread(() -> {
            try {
                runSync(manualTrigger);
            } finally {
                RUNNING.set(false);
            }
        }, "cnefe-mvt-token-sync");
        worker.setDaemon(true);
        worker.start();
    }

    private static void runSync(boolean manualTrigger) {
        if (!manualTrigger) {
            try {
                Thread.sleep(STARTUP_DELAY_MS);
            } catch (InterruptedException ie) {
                Thread.currentThread().interrupt();
                return;
            }
        }

        String uid = resolveAuthenticatedUserId();
        if (uid == null || !uid.matches("\\d+")) {
            if (manualTrigger) {
                notifyUser(
                    "Não foi possível confirmar sua conta OSM no JOSM.<br>" +
                    "<small>Verifique se o perfil está ativado no <b>Manage accounts</b> ou autenticado em <b>Editar → Preferências (F12) → Conexão OSM</b>.</small>"
                );
            }
            return;
        }

        try {
            String endpoint = DEFAULT_API_URL + "?uid=" + URLEncoder.encode(uid, StandardCharsets.UTF_8);

            HttpClient client = HttpClient.newBuilder()
                .followRedirects(HttpClient.Redirect.NORMAL)
                .connectTimeout(Duration.ofSeconds(15))
                .build();

            HttpRequest request = HttpRequest.newBuilder(URI.create(endpoint))
                .timeout(Duration.ofSeconds(20))
                .header("Accept", "application/json")
                .GET()
                .build();

            HttpResponse<String> response = client.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                if (manualTrigger) {
                    notifyUser("Falha ao consultar API de token MVT (HTTP " + response.statusCode() + ").");
                }
                return;
            }

            String body = response.body() != null ? response.body() : "";
            boolean ok = extractBoolean(body, "ok", false);
            boolean approved = extractBoolean(body, "approved", false);
            String mvtUrl = extractString(body, "mvt_url");
            String expiresStatus = extractString(body, "expires_status");
            String message = extractString(body, "message");

            if (!ok) {
                if (manualTrigger) {
                    notifyUser(message.isEmpty() ? "Resposta inválida da API de token MVT." : escapeHtml(message));
                }
                return;
            }

            if (!approved || mvtUrl.isEmpty()) {
                if (manualTrigger) {
                    String detail = !message.isEmpty() ? message : "Acesso MVT não liberado no momento.";
                    if (!expiresStatus.isEmpty()) {
                        detail += " (" + expiresStatus + ")";
                    }
                    notifyUser(escapeHtml(detail));
                }
                return;
            }

            String previousUrl = Config.getPref().get(CnefeConfigAction.PREF_MVT_URL, "");
            String normalizedNew = CnefeImageryManager.normalizeMvtUrl(mvtUrl);
            String normalizedPrev = CnefeImageryManager.normalizeMvtUrl(previousUrl);
            boolean urlChanged = !Objects.equals(normalizedNew, normalizedPrev);

            SwingUtilities.invokeAndWait(() -> {
                CnefeImageryManager.syncImageryEntry(normalizedNew, previousUrl);
                Config.getPref().put(CnefeConfigAction.PREF_MVT_URL, normalizedNew);
            });

            if (urlChanged || manualTrigger) {
                String statusInfo = !expiresStatus.isEmpty() ? "<br><small>" + escapeHtml(expiresStatus) + "</small>" : "";
                String verb = urlChanged ? "atualizada" : "sincronizada";
                notifyUser("Camada <b>" + CnefeImageryManager.LAYER_NAME + "</b> " + verb + " (UID " + uid + ")." + statusInfo);
            }
        } catch (InterruptedException ie) {
            Thread.currentThread().interrupt();
        } catch (Exception ex) {
            if (manualTrigger) {
                notifyUser("Erro ao sincronizar token MVT: " + escapeHtml(ex.getMessage() != null ? ex.getMessage() : ex.getClass().getSimpleName()));
            }
        }
    }

    private static boolean extractBoolean(String json, String key, boolean defaultValue) {
        Matcher m = Pattern.compile("\"" + Pattern.quote(key) + "\"\\s*:\\s*(true|false)", Pattern.CASE_INSENSITIVE).matcher(json);
        if (m.find()) {
            return Boolean.parseBoolean(m.group(1));
        }
        return defaultValue;
    }

    private static String extractString(String json, String key) {
        Matcher m = Pattern.compile("\"" + Pattern.quote(key) + "\"\\s*:\\s*\"((?:\\\\.|[^\"\\\\])*)\"").matcher(json);
        if (m.find()) {
            return unescapeJson(m.group(1));
        }
        return "";
    }

    private static String unescapeJson(String raw) {
        return raw
            .replace("\\/", "/")
            .replace("\\\"", "\"")
            .replace("\\\\", "\\")
            .replace("\\n", "\n")
            .replace("\\r", "\r")
            .replace("\\t", "\t");
    }

    private static String escapeHtml(String s) {
        return s.replace("&", "&amp;")
            .replace("<", "&lt;")
            .replace(">", "&gt;")
            .replace("\"", "&quot;");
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
