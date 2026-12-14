package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.AutoScaleAction;
import org.openstreetmap.josm.data.osm.DataSelectionListener;
import org.openstreetmap.josm.data.osm.event.SelectionEventManager;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerAddEvent;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerChangeListener;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerOrderChangeEvent;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerRemoveEvent;
import org.openstreetmap.josm.gui.mappaint.MapPaintStyles;
import org.openstreetmap.josm.gui.mappaint.StyleSource;
import org.openstreetmap.josm.tools.Logging;

import javax.swing.SwingUtilities;
import java.util.List;

public final class CnefeSelectionHighlightManager implements DataSelectionListener, LayerChangeListener {

    private static final String TARGET_STYLE_NAME = "CNEFE - Destaca selecionados, esmaece os demais";
    private static final CnefeSelectionHighlightManager INSTANCE = new CnefeSelectionHighlightManager();

    private boolean registered = false;
    private boolean enabled = true;

    private CnefeSelectionHighlightManager() {
    }

    public static CnefeSelectionHighlightManager getInstance() {
        return INSTANCE;
    }

    public synchronized boolean isEnabled() {
        return enabled;
    }

    public synchronized void setEnabled(boolean enabled) {
        this.enabled = enabled;
        if (enabled) {
            register();
            updateStyleForCurrentSelection(true);
        } else {
            unregister();
            setTargetStyleActive(false, false);
        }
    }

    public synchronized void register() {
        if (registered) {
            return;
        }
        SelectionEventManager.getInstance().addSelectionListener(this);
        MainApplication.getLayerManager().addLayerChangeListener(this);
        registered = true;
        if (enabled) {
            updateStyleForCurrentSelection(false);
        }
    }

    public synchronized void unregister() {
        if (!registered) {
            return;
        }
        SelectionEventManager.getInstance().removeSelectionListener(this);
        MainApplication.getLayerManager().removeLayerChangeListener(this);
        registered = false;
    }

    @Override
    public void selectionChanged(SelectionChangeEvent event) {
        if (!enabled) {
            return;
        }
        boolean hasSelection = event != null && event.getSelection() != null && !event.getSelection().isEmpty();
        setTargetStyleActive(hasSelection, hasSelection);
    }

    @Override
    public void layerAdded(LayerAddEvent e) {
        if (enabled) {
            updateStyleForCurrentSelection(false);
        }
    }

    @Override
    public void layerRemoving(LayerRemoveEvent e) {
        if (enabled) {
            SwingUtilities.invokeLater(() -> updateStyleForCurrentSelection(false));
        }
    }

    @Override
    public void layerOrderChanged(LayerOrderChangeEvent e) {
        if (enabled) {
            updateStyleForCurrentSelection(false);
        }
    }

    private void updateStyleForCurrentSelection(boolean zoomIfSelected) {
        if (!enabled) {
            setTargetStyleActive(false, false);
            return;
        }
        boolean hasSelection = false;
        if (MainApplication.getLayerManager() != null && MainApplication.getLayerManager().getActiveDataSet() != null) {
            hasSelection = !MainApplication.getLayerManager().getActiveDataSet().getSelected().isEmpty();
        }
        setTargetStyleActive(hasSelection, zoomIfSelected && hasSelection);
    }

    private void setTargetStyleActive(boolean shouldBeActive, boolean zoomToSelection) {
        SwingUtilities.invokeLater(() -> {
            try {
                if (MapPaintStyles.getStyles() != null) {
                    List<StyleSource> sources = MapPaintStyles.getStyles().getStyleSources();
                    for (int i = 0; i < sources.size(); i++) {
                        StyleSource source = sources.get(i);
                        if (source != null && matchesTargetStyle(source)) {
                            if (source.active != shouldBeActive) {
                                MapPaintStyles.toggleStyleActive(i);
                            }
                            break;
                        }
                    }
                }
            } catch (Throwable t) {
                Logging.warn("CNEFE 2022: não foi possível alternar estilo de pintura: " + t.getMessage());
            }

            if (zoomToSelection) {
                try {
                    if (MainApplication.getMap() != null
                        && MainApplication.getMap().mapView != null
                        && MainApplication.getLayerManager() != null
                        && MainApplication.getLayerManager().getActiveDataSet() != null
                        && !MainApplication.getLayerManager().getActiveDataSet().getSelected().isEmpty()) {
                        AutoScaleAction.zoomToSelection();
                    }
                } catch (Throwable t) {
                    Logging.warn("CNEFE 2022: não foi possível aplicar zoom para a seleção: " + t.getMessage());
                }
            }
        });
    }

    private static boolean matchesTargetStyle(StyleSource source) {
        String title = source.title != null ? source.title.trim() : "";
        String name = source.name != null ? source.name.trim() : "";
        return TARGET_STYLE_NAME.equalsIgnoreCase(title) || TARGET_STYLE_NAME.equalsIgnoreCase(name);
    }
}
