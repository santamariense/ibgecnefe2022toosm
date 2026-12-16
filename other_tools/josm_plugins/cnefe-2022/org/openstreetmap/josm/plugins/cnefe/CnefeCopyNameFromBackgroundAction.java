package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.ToggleAction;
import org.openstreetmap.josm.data.Bounds;
import org.openstreetmap.josm.data.coor.EastNorth;
import org.openstreetmap.josm.data.coor.LatLon;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.MapView;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.gui.layer.Layer;
import org.openstreetmap.josm.gui.layer.MapViewPaintable;
import org.openstreetmap.josm.gui.layer.OsmDataLayer;
import org.openstreetmap.josm.tools.Logging;
import org.openstreetmap.josm.tools.Shortcut;

import javax.swing.JOptionPane;
import javax.swing.SwingUtilities;
import java.awt.AlphaComposite;
import java.awt.Color;
import java.awt.Cursor;
import java.awt.Font;
import java.awt.FontMetrics;
import java.awt.Graphics2D;
import java.awt.Point;
import java.awt.RenderingHints;
import java.awt.Toolkit;
import java.awt.datatransfer.StringSelection;
import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;
import java.awt.event.MouseAdapter;
import java.awt.event.MouseEvent;
import java.awt.event.MouseMotionAdapter;
import java.awt.geom.Line2D;
import java.awt.geom.Point2D;
import java.lang.reflect.Method;
import java.util.Collection;
import java.util.Collections;
import java.util.List;
import java.util.Map;

public class CnefeCopyNameFromBackgroundAction extends ToggleAction {

    private static final double MAX_PIXEL_DISTANCE = 14.0;
    private static final String CURSOR_HINT_TEXT = "copiar name=* da camada de fundo";
    private static final Cursor COPY_CURSOR = Cursor.getPredefinedCursor(Cursor.CROSSHAIR_CURSOR);
    private static final CnefeCopyNameFromBackgroundAction INSTANCE = new CnefeCopyNameFromBackgroundAction();

    private Point currentPointerPoint = null;
    private final CursorHintPaintable cursorHintPaintable = new CursorHintPaintable();

    private final MouseAdapter mapClickListener = new MouseAdapter() {
        @Override
        public void mouseClicked(MouseEvent e) {
            if (!isSelected() || !SwingUtilities.isLeftMouseButton(e) || e.getClickCount() != 1) {
                return;
            }
            if (hasSelectionInActiveDataSet()) {
                return;
            }
            currentPointerPoint = e.getPoint();
            String copiedName = findStreetNameAtClick(e.getPoint());
            if (copiedName != null && !copiedName.trim().isEmpty()) {
                copyToClipboard(copiedName.trim());
                new Notification("Copiado name=\"" + copiedName.trim() + "\" (highway=*) para a área de transferência.")
                    .setIcon(JOptionPane.INFORMATION_MESSAGE)
                    .show();
            } else {
                new Notification("Nenhuma rua (highway=*) com tag name=* encontrada na camada de fundo neste ponto.")
                    .setIcon(JOptionPane.WARNING_MESSAGE)
                    .show();
            }
        }

        @Override
        public void mouseExited(MouseEvent e) {
            currentPointerPoint = null;
            repaintMap();
        }
    };

    private final MouseMotionAdapter mapMotionListener = new MouseMotionAdapter() {
        @Override
        public void mouseMoved(MouseEvent e) {
            if (!isSelected()) {
                return;
            }
            currentPointerPoint = e.getPoint();
            repaintMap();
        }

        @Override
        public void mouseDragged(MouseEvent e) {
            if (!isSelected()) {
                return;
            }
            currentPointerPoint = e.getPoint();
            repaintMap();
        }
    };

    private CnefeCopyNameFromBackgroundAction() {
        super(
            "Copiar name=* da camada de fundo",
            "background_copy",
            "Ativa/desativa o modo de clique para copiar name=* de ruas (highway=*) em camadas de fundo (MVT ou dados)",
            Shortcut.registerShortcut(
                "cnefe:copyNameFromBackground",
                "CNEFE: Copiar name=* da camada de fundo",
                KeyEvent.VK_UNDEFINED,
                Shortcut.NONE
            ),
            true
        );
        setSelected(false);
    }

    public static CnefeCopyNameFromBackgroundAction getInstance() {
        return INSTANCE;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        toggleSelectedState(e);
        notifySelectedState();
        applyModeState(isSelected());
    }

    public void applyModeState(boolean active) {
        MapView mv = getMapView();
        if (mv == null) {
            return;
        }
        mv.removeMouseListener(mapClickListener);
        mv.removeMouseMotionListener(mapMotionListener);
        mv.removeTemporaryLayer(cursorHintPaintable);

        if (active) {
            mv.addMouseListener(mapClickListener);
            mv.addMouseMotionListener(mapMotionListener);
            mv.addTemporaryLayer(cursorHintPaintable);
            mv.setCursor(COPY_CURSOR);
        } else {
            currentPointerPoint = null;
            mv.setCursor(Cursor.getDefaultCursor());
        }
        mv.repaint();
    }

    private static boolean hasSelectionInActiveDataSet() {
        if (MainApplication.getLayerManager() == null) {
            return false;
        }
        DataSet activeDs = MainApplication.getLayerManager().getActiveDataSet();
        return activeDs != null && !activeDs.selectionEmpty();
    }

    private String findStreetNameAtClick(Point clickPoint) {
        MapView mv = getMapView();
        if (mv == null || MainApplication.getLayerManager() == null) {
            return null;
        }

        Layer activeLayer = MainApplication.getLayerManager().getActiveLayer();
        List<Layer> layers = MainApplication.getLayerManager().getLayers();

        for (Layer layer : layers) {
            if (layer == null || layer == activeLayer || !layer.isVisible()) {
                continue;
            }
            if (layer instanceof OsmDataLayer) {
                String fromOsm = findNearestNamedStreetInOsmData((OsmDataLayer) layer, mv, clickPoint);
                if (fromOsm != null) {
                    return fromOsm;
                }
            } else {
                String fromMvt = findNearestNamedStreetInMvtOrVectorLayer(layer, mv, clickPoint);
                if (fromMvt != null) {
                    return fromMvt;
                }
            }
        }
        return null;
    }

    private static boolean hasNonEmptyHighwayAndName(String highwayVal, String nameVal) {
        return highwayVal != null && !highwayVal.trim().isEmpty()
            && nameVal != null && !nameVal.trim().isEmpty();
    }

    private static String findNearestNamedStreetInOsmData(OsmDataLayer dataLayer, MapView mv, Point clickPoint) {
        DataSet ds = dataLayer.getDataSet();
        if (ds == null) {
            return null;
        }

        double bestDist = MAX_PIXEL_DISTANCE;
        String bestName = null;

        for (Way way : ds.getWays()) {
            if (way.isDeleted() || !way.hasTag("highway") || !way.hasTag("name")) {
                continue;
            }
            String highwayVal = way.get("highway");
            String nameVal = way.get("name");
            if (!hasNonEmptyHighwayAndName(highwayVal, nameVal)) {
                continue;
            }
            double dist = distanceToWayPixels(way, mv, clickPoint);
            if (dist <= bestDist) {
                bestDist = dist;
                bestName = nameVal.trim();
            }
        }

        for (Node node : ds.getNodes()) {
            if (node.isDeleted() || !node.hasTag("highway") || !node.hasTag("name")) {
                continue;
            }
            String highwayVal = node.get("highway");
            String nameVal = node.get("name");
            if (!hasNonEmptyHighwayAndName(highwayVal, nameVal)) {
                continue;
            }
            EastNorth en = node.getEastNorth();
            if (en == null) {
                continue;
            }
            double dist = mv.getPoint2D(en).distance(clickPoint);
            if (dist <= bestDist) {
                bestDist = dist;
                bestName = nameVal.trim();
            }
        }

        return bestName;
    }

    private static double distanceToWayPixels(Way way, MapView mv, Point clickPoint) {
        List<Node> nodes = way.getNodes();
        if (nodes.size() < 2) {
            return Double.MAX_VALUE;
        }
        double minDist = Double.MAX_VALUE;
        for (int i = 0; i < nodes.size() - 1; i++) {
            EastNorth en1 = nodes.get(i).getEastNorth();
            EastNorth en2 = nodes.get(i + 1).getEastNorth();
            if (en1 == null || en2 == null) {
                continue;
            }
            Point2D p1 = mv.getPoint2D(en1);
            Point2D p2 = mv.getPoint2D(en2);
            double d = Line2D.ptSegDist(
                p1.getX(), p1.getY(),
                p2.getX(), p2.getY(),
                clickPoint.getX(), clickPoint.getY()
            );
            if (d < minDist) {
                minDist = d;
            }
        }
        return minDist;
    }

    private static String findNearestNamedStreetInMvtOrVectorLayer(Layer layer, MapView mv, Point clickPoint) {
        try {
            Object vectorDataSet = invokeZeroArg(layer, "getData");
            if (vectorDataSet == null) {
                vectorDataSet = invokeZeroArg(layer, "getDataSet");
            }
            if (vectorDataSet == null) {
                return null;
            }

            Collection<?> primitives = extractPrimitivesFromVectorDataSet(vectorDataSet);
            if (primitives == null || primitives.isEmpty()) {
                return null;
            }

            double bestDist = MAX_PIXEL_DISTANCE;
            String bestName = null;

            for (Object prim : primitives) {
                if (prim == null || isDeletedPrimitive(prim)) {
                    continue;
                }
                String highwayVal = getTagValue(prim, "highway");
                String nameVal = getTagValue(prim, "name");
                if (!hasNonEmptyHighwayAndName(highwayVal, nameVal)) {
                    continue;
                }

                double dist = distanceToVectorPrimitivePixels(prim, mv, clickPoint);
                if (dist <= bestDist) {
                    bestDist = dist;
                    bestName = nameVal.trim();
                }
            }

            return bestName;
        } catch (Throwable t) {
            Logging.debug("CNEFE 2022: falha ao consultar camada MVT: " + t.getMessage());
            return null;
        }
    }

    @SuppressWarnings("unchecked")
    private static Collection<?> extractPrimitivesFromVectorDataSet(Object vectorDataSet) {
        try {
            Method allPrim = vectorDataSet.getClass().getMethod("allPrimitives");
            Object res = allPrim.invoke(vectorDataSet);
            if (res instanceof Collection<?>) {
                return (Collection<?>) res;
            }
        } catch (Exception ignored) {
        }
        try {
            Method getPrim = vectorDataSet.getClass().getMethod("getPrimitives", java.util.function.Predicate.class);
            Object res = getPrim.invoke(vectorDataSet, (java.util.function.Predicate<Object>) p -> true);
            if (res instanceof Collection<?>) {
                return (Collection<?>) res;
            }
        } catch (Exception ignored) {
        }
        return Collections.emptyList();
    }

    private static boolean isDeletedPrimitive(Object prim) {
        try {
            Object del = invokeZeroArg(prim, "isDeleted");
            return Boolean.TRUE.equals(del);
        } catch (Exception ignored) {
            return false;
        }
    }

    private static String getTagValue(Object prim, String key) {
        try {
            Method getMethod = prim.getClass().getMethod("get", String.class);
            Object val = getMethod.invoke(prim, key);
            if (val != null) {
                return val.toString();
            }
        } catch (Exception ignored) {
        }
        try {
            Method getKeys = prim.getClass().getMethod("getKeys");
            Object keysObj = getKeys.invoke(prim);
            if (keysObj instanceof Map<?, ?>) {
                Object val = ((Map<?, ?>) keysObj).get(key);
                if (val != null) {
                    return val.toString();
                }
            }
        } catch (Exception ignored) {
        }
        return null;
    }

    private static double distanceToVectorPrimitivePixels(Object prim, MapView mv, Point clickPoint) {
        try {
            Object nodesObj = invokeZeroArg(prim, "getNodes");
            if (nodesObj instanceof List<?>) {
                List<?> nodes = (List<?>) nodesObj;
                if (nodes.size() >= 2) {
                    double minDist = Double.MAX_VALUE;
                    for (int i = 0; i < nodes.size() - 1; i++) {
                        Point2D p1 = extractScreenPoint(nodes.get(i), mv);
                        Point2D p2 = extractScreenPoint(nodes.get(i + 1), mv);
                        if (p1 == null || p2 == null) {
                            continue;
                        }
                        double d = Line2D.ptSegDist(
                            p1.getX(), p1.getY(),
                            p2.getX(), p2.getY(),
                            clickPoint.getX(), clickPoint.getY()
                        );
                        if (d < minDist) {
                            minDist = d;
                        }
                    }
                    return minDist;
                }
            }
        } catch (Exception ignored) {
        }

        Point2D pt = extractScreenPoint(prim, mv);
        if (pt != null) {
            return pt.distance(clickPoint);
        }
        return Double.MAX_VALUE;
    }

    private static Point2D extractScreenPoint(Object nodeLike, MapView mv) {
        if (nodeLike == null) {
            return null;
        }
        try {
            Object enObj = invokeZeroArg(nodeLike, "getEastNorth");
            if (enObj instanceof EastNorth) {
                return mv.getPoint2D((EastNorth) enObj);
            }
        } catch (Exception ignored) {
        }
        try {
            Object llObj = invokeZeroArg(nodeLike, "getCoor");
            if (llObj instanceof LatLon) {
                return mv.getPoint2D((LatLon) llObj);
            }
        } catch (Exception ignored) {
        }
        try {
            Object llObj = invokeZeroArg(nodeLike, "getLatLon");
            if (llObj instanceof LatLon) {
                return mv.getPoint2D((LatLon) llObj);
            }
        } catch (Exception ignored) {
        }
        return null;
    }

    private static Object invokeZeroArg(Object target, String methodName) {
        if (target == null) {
            return null;
        }
        try {
            Method m = target.getClass().getMethod(methodName);
            return m.invoke(target);
        } catch (Exception ignored) {
            return null;
        }
    }

    private static void copyToClipboard(String text) {
        StringSelection selection = new StringSelection(text);
        Toolkit.getDefaultToolkit().getSystemClipboard().setContents(selection, selection);
    }

    private static MapView getMapView() {
        if (MainApplication.getMap() != null && MainApplication.getMap().mapView != null) {
            return MainApplication.getMap().mapView;
        }
        return null;
    }

    private void repaintMap() {
        MapView mv = getMapView();
        if (mv != null) {
            mv.repaint();
        }
    }

    private final class CursorHintPaintable implements MapViewPaintable {
        @Override
        public void paint(Graphics2D g, MapView mv, Bounds bbox) {
            if (!isSelected() || currentPointerPoint == null || mv == null) {
                return;
            }

            Graphics2D g2 = (Graphics2D) g.create();
            try {
                g2.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
                g2.setFont(new Font(Font.SANS_SERIF, Font.PLAIN, 12));
                FontMetrics fm = g2.getFontMetrics();

                int padX = 8;
                int padY = 4;
                int boxW = fm.stringWidth(CURSOR_HINT_TEXT) + padX * 2;
                int boxH = fm.getHeight() + padY * 2;

                int x = currentPointerPoint.x + 16;
                int y = currentPointerPoint.y + 18;

                if (x + boxW > mv.getWidth() - 6) {
                    x = Math.max(6, currentPointerPoint.x - boxW - 12);
                }
                if (y + boxH > mv.getHeight() - 6) {
                    y = Math.max(6, currentPointerPoint.y - boxH - 12);
                }

                g2.setComposite(AlphaComposite.getInstance(AlphaComposite.SRC_OVER, 0.92f));
                g2.setColor(new Color(28, 32, 38));
                g2.fillRoundRect(x, y, boxW, boxH, 8, 8);

                g2.setColor(new Color(0, 195, 255));
                g2.drawRoundRect(x, y, boxW, boxH, 8, 8);

                g2.setComposite(AlphaComposite.getInstance(AlphaComposite.SRC_OVER, 1.0f));
                g2.setColor(Color.WHITE);
                g2.drawString(CURSOR_HINT_TEXT, x + padX, y + padY + fm.getAscent());
            } finally {
                g2.dispose();
            }
        }
    }
    
    public void forceState(boolean active) {
        boolean effective = active && CnefePlugin.isPluginEnabled();
        setSelected(effective);
        notifySelectedState();
        applyModeState(effective);
    }
}
