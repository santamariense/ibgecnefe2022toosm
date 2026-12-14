package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.coor.EastNorth;
import org.openstreetmap.josm.data.coor.LatLon;
import org.openstreetmap.josm.data.projection.ProjectionRegistry;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.MapView;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.tools.ImageProvider;

import javax.swing.AbstractAction;
import javax.swing.JMenu;
import javax.swing.JMenuItem;
import javax.swing.SwingUtilities;
import java.awt.Desktop;
import java.awt.event.ActionEvent;
import java.net.URI;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;

public final class CnefeLinksMenuFactory {

    private static final String BASE_URL = "https://cnefe.mapaslivre.com.br/";

    private CnefeLinksMenuFactory() {
    }

    private static final class LinkEntry {
        final String label;
        final String url;
        final boolean isMap;
        final String mapSuffix;
        final List<LinkEntry> subitems;

        LinkEntry(String label, String url, boolean isMap, LinkEntry... subitems) {
            this(label, url, isMap, "", subitems);
        }

        LinkEntry(String label, String url, boolean isMap, String mapSuffix, LinkEntry... subitems) {
            this.label = label;
            this.url = url;
            this.isMap = isMap;
            this.mapSuffix = mapSuffix != null ? mapSuffix : "";
            this.subitems = subitems != null ? Arrays.asList(subitems) : new ArrayList<>();
        }
    }

    private static final class SectionEntry {
        final String label;
        final List<LinkEntry> items;

        SectionEntry(String label, LinkEntry... items) {
            this.label = label;
            this.items = Arrays.asList(items);
        }
    }

    private static List<SectionEntry> buildSections() {
        return Arrays.asList(
            new SectionEntry(
                "Portal CNEFE",
                new LinkEntry("Homepage", "https://cnefe.mapaslivre.com.br/", false),
                new LinkEntry("Painel do Usuário (Dividir para conquistar)", "https://cnefe.mapaslivre.com.br/painel-usuario/", false)
            ),
            new SectionEntry(
                "Ferramentas de Mapa",
                new LinkEntry(
                    "Logradouros (Alta Prioridade)",
                    "logradouros.php",
                    true,
                    new LinkEntry("↳ Faces de Logradouros", "faces.php", true)
                ),
                new LinkEntry("Bairros (Alta Prioridade)", "bairros.php", true),
                new LinkEntry("CEPs", "ceps.php", true),
                new LinkEntry(
                    "Revisão Endereços - Nominatim QA - Nomes de Ruas Incompatíveis",
                    "https://nominatim.org/qa/",
                    true,
                    "&layer=addr_street_wrong_name"
                )
            ),
            new SectionEntry(
                "Tabelas e Padronizações",
                new LinkEntry("Dicionário de normalizações", "dicionario.php", false),
                new LinkEntry("POIs", "pois.php", false),
                new LinkEntry("Entenda o Projeto", "entenda.php", false)
            ),
            new SectionEntry(
                "Gerenciamento",
                new LinkEntry("Estatísticas e Gerenciamento", "estatisticas_gerenciamento.php", false)
            ),
            new SectionEntry(
                "Documentação",
                new LinkEntry("Repositório (GitHub)", "https://github.com/santamariense/ibgecnefe2022toosm", false)
            ),
            new SectionEntry(
                "Extras",
                new LinkEntry("Dicas Rápidas de JOSM", "https://santamariense.github.io/dicas_rapidas_josm/", false)
            )
        );
    }

    public static JMenu createLinksSubmenu() {
        JMenu submenu = new JMenu("Links e Ferramentas Web");

        boolean firstSection = true;
        for (SectionEntry section : buildSections()) {
            if (section.items.isEmpty()) continue;

            if (!firstSection) {
                submenu.addSeparator();
            }
            firstSection = false;

            JMenuItem headerItem = new JMenuItem(section.label.toUpperCase(Locale.ROOT));
            headerItem.setEnabled(false);
            submenu.add(headerItem);

            for (LinkEntry entry : section.items) {
                submenu.add(createActionItem(entry, false));
                for (LinkEntry sub : entry.subitems) {
                    submenu.add(createActionItem(sub, true));
                }
            }
        }

        return submenu;
    }

    private static JMenuItem createActionItem(LinkEntry entry, boolean isSubitem) {
        String displayLabel = isSubitem && !entry.label.startsWith("  ")
            ? "  " + entry.label
            : entry.label;

        JMenuItem item = new JMenuItem(new AbstractAction(displayLabel) {
            @Override
            public void actionPerformed(ActionEvent e) {
                openInBrowser(resolveUrl(entry));
            }
        });
        item.setToolTipText(entry.isMap
            ? entry.url + " (envia zoom e coordenada atuais do JOSM)"
            : entry.url);
        return item;
    }

    private static LatLon getCenterLatLon(MapView mv) {
        if (mv == null) return null;
        EastNorth en = mv.getCenter();
        if (en == null) return null;
        return ProjectionRegistry.getProjection().eastNorth2latlon(en);
    }

    private static String resolveUrl(LinkEntry entry) {
        String rawUrl = entry.url;
        String fullUrl = rawUrl.startsWith("http://") || rawUrl.startsWith("https://")
            ? rawUrl
            : BASE_URL + rawUrl.replaceFirst("^/+", "");

        if (!entry.isMap) {
            return fullUrl;
        }

        MapView mv = MainApplication.getMap() != null ? MainApplication.getMap().mapView : null;
        LatLon center = getCenterLatLon(mv);
        if (center == null || Double.isNaN(center.lat()) || Double.isNaN(center.lon())) {
            return fullUrl;
        }

        int zoom = estimateOsmZoom(mv, center);
        String anchor = String.format(
            Locale.ROOT,
            "#map=%d/%.5f/%.5f%s",
            zoom,
            center.lat(),
            center.lon(),
            entry.mapSuffix
        );
        return fullUrl + anchor;
    }

    private static int estimateOsmZoom(MapView mv, LatLon center) {
        try {
            double scale = mv.getScale();
            if (scale <= 0) return 15;
            double latRad = Math.toRadians(center.lat());
            double metersPerPxAtZoom0 = 156543.03392 * Math.cos(latRad);
            double zoom = Math.log(metersPerPxAtZoom0 / scale) / Math.log(2.0);
            return Math.max(2, Math.min(20, (int) Math.round(zoom)));
        } catch (Exception ignored) {
            return 15;
        }
    }

    private static void openInBrowser(String url) {
        new Thread(() -> {
            try {
                if (Desktop.isDesktopSupported() && Desktop.getDesktop().isSupported(Desktop.Action.BROWSE)) {
                    Desktop.getDesktop().browse(new URI(url));
                    return;
                }
                new ProcessBuilder("xdg-open", url).start();
            } catch (Exception ex) {
                SwingUtilities.invokeLater(() -> {
                    Notification n = new Notification(
                        "<b>CNEFE 2022</b><br>Não foi possível abrir o navegador automaticamente:<br>" + url
                    ).setIcon(ImageProvider.get("warning-small")).setDuration(6000);
                    n.show();
                });
            }
        }, "cnefe-open-url").start();
    }
}
