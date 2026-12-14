package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.imagery.ImageryInfo;
import org.openstreetmap.josm.data.imagery.ImageryLayerInfo;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.tools.ImageProvider;

import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

public final class CnefeImageryManager {

    public static final String LAYER_NAME = "CNEFE 2022 / IBGE";
    public static final int DEFAULT_MAX_ZOOM = 25;

    private CnefeImageryManager() {
    }

    public static String normalizeMvtUrl(String rawUrl) {
        if (rawUrl == null) {
            return "";
        }
        String url = rawUrl.trim();
        if (url.isEmpty()) {
            return "";
        }

        // Remove prefixo "mvt[25]:" ou "mvt:" caso o usuário cole a string completa do JOSM
        url = url.replaceFirst("(?i)^mvt(\\[\\d+\\])?:", "").trim();

        // Normaliza z={z} para z={zoom} (padrão esperado no JOSM)
        url = url.replaceAll("([?&]z=)\\{z\\}", "$1{zoom}");
        if (!url.contains("{zoom}") && url.contains("{z}")) {
            url = url.replace("{z}", "{zoom}");
        }

        return url;
    }

    public static boolean isValidHttpUrl(String url) {
        if (url == null || url.isBlank()) {
            return false;
        }
        String lower = url.trim().toLowerCase();
        return lower.startsWith("https://") || lower.startsWith("http://");
    }

    public static void syncImageryEntry(String rawUrl, String previousSavedUrl) {
        String normalizedUrl = normalizeMvtUrl(rawUrl);
        String prevNormalized = normalizeMvtUrl(previousSavedUrl);

        if (normalizedUrl.isEmpty()) {
            removeImageryEntry(prevNormalized);
            return;
        }

        if (!isValidHttpUrl(normalizedUrl)) {
            throw new IllegalArgumentException("A URL MVT deve começar com http:// ou https://.");
        }

        ImageryInfo newInfo = buildImageryInfo(normalizedUrl);

        List<ImageryInfo> existingLayers = new ArrayList<>(ImageryLayerInfo.instance.getLayers());
        List<ImageryInfo> updatedLayers = new ArrayList<>();
        boolean replaced = false;

        for (ImageryInfo info : existingLayers) {
            boolean sameName = LAYER_NAME.equalsIgnoreCase(info.getName());
            boolean sameUrl = Objects.equals(normalizeMvtUrl(info.getUrl()), normalizedUrl)
                || (!prevNormalized.isEmpty() && Objects.equals(normalizeMvtUrl(info.getUrl()), prevNormalized));

            if (sameName || sameUrl) {
                if (!replaced) {
                    updatedLayers.add(newInfo);
                    replaced = true;
                }
            } else {
                updatedLayers.add(info);
            }
        }

        if (!replaced) {
            updatedLayers.add(newInfo);
        }

        ImageryLayerInfo.instance.clear();
        for (ImageryInfo info : updatedLayers) {
            ImageryLayerInfo.instance.add(info);
        }

        persistImageryLayers();
    }

    public static void removeImageryEntry(String previousSavedUrl) {
        String prevNormalized = normalizeMvtUrl(previousSavedUrl);
        List<ImageryInfo> existingLayers = new ArrayList<>(ImageryLayerInfo.instance.getLayers());
        List<ImageryInfo> remaining = new ArrayList<>();
        boolean removed = false;

        for (ImageryInfo info : existingLayers) {
            boolean matches = LAYER_NAME.equalsIgnoreCase(info.getName())
                || (!prevNormalized.isEmpty() && Objects.equals(normalizeMvtUrl(info.getUrl()), prevNormalized));
            if (matches) {
                removed = true;
            } else {
                remaining.add(info);
            }
        }

        if (removed) {
            ImageryLayerInfo.instance.clear();
            for (ImageryInfo info : remaining) {
                ImageryLayerInfo.instance.add(info);
            }
            persistImageryLayers();
        }
    }

    private static ImageryInfo buildImageryInfo(String url) {
        ImageryInfo info = new ImageryInfo(LAYER_NAME, url);
        info.setImageryType(ImageryInfo.ImageryType.MVT);
        info.setDefaultMaxZoom(DEFAULT_MAX_ZOOM);
        return info;
    }

    private static void persistImageryLayers() {
        try {
            Method saveWithBoolean = ImageryLayerInfo.class.getMethod("save", boolean.class);
            saveWithBoolean.invoke(ImageryLayerInfo.instance, true);
            return;
        } catch (NoSuchMethodException ignored) {
        } catch (Exception ignored) {
        }

        try {
            Method saveNoArgs = ImageryLayerInfo.class.getMethod("save");
            saveNoArgs.invoke(ImageryLayerInfo.instance);
        } catch (Exception ignored) {
        }
    }

    public static void notifyImageryUpdated(String message) {
        if (MainApplication.getMainFrame() != null) {
            Notification n = new Notification("<b>CNEFE 2022</b><br>" + message)
                .setDuration(5000);
            try {
                var icon = ImageProvider.get("info.small");
                if (icon != null) {
                    n.setIcon(icon);
                }
            } catch (Throwable ignored) {
                // Evita que falha ao localizar ícone dispare erro fatal no JOSM
            }
            n.show();
        }
    }
}
