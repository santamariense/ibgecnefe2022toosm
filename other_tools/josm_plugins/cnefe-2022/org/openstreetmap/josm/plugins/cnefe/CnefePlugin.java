package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.osm.DataSelectionListener;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.data.preferences.sources.SourceEntry;
import org.openstreetmap.josm.data.preferences.sources.SourceType;
import org.openstreetmap.josm.data.validation.OsmValidator;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.layer.Layer;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerAddEvent;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerChangeListener;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerOrderChangeEvent;
import org.openstreetmap.josm.gui.layer.LayerManager.LayerRemoveEvent;
import org.openstreetmap.josm.gui.layer.MainLayerManager.ActiveLayerChangeEvent;
import org.openstreetmap.josm.gui.layer.MainLayerManager.ActiveLayerChangeListener;
import org.openstreetmap.josm.gui.mappaint.MapPaintStyles;
import org.openstreetmap.josm.gui.mappaint.StyleSource;
import org.openstreetmap.josm.plugins.Plugin;
import org.openstreetmap.josm.plugins.PluginInformation;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.Logging;

import javax.swing.AbstractButton;
import javax.swing.Action;
import javax.swing.BorderFactory;
import javax.swing.JCheckBoxMenuItem;
import javax.swing.JMenu;
import javax.swing.JMenuBar;
import javax.swing.JMenuItem;
import javax.swing.JToolBar;
import javax.swing.SwingUtilities;
import javax.swing.Timer;
import java.awt.Color;
import java.awt.Component;
import java.awt.Container;
import java.awt.Font;
import java.awt.event.ContainerAdapter;
import java.awt.event.ContainerEvent;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

public class CnefePlugin extends Plugin {

    private static final String PREF_PLUGIN_ENABLED = "cnefe.plugin.enabled";
    private static final String PREF_PLUGIN_INITIALIZED = "cnefe.plugin.initialized";
    private static final String PREF_TOOLBAR = "toolbar";
    public static final String PREF_TOOLBAR_ENABLED_IDS = "plugins.cnefe.toolbar.enabled.ids";

    private static final String STYLED_CLIENT_PROP = "cnefe.yellow.styled";
    private static final String COLOURED_STREETS_NAME = "Coloured Streets";
    private static final String COLOURED_STREETS_URL =
        "https://josm.openstreetmap.de/josmfile?page=Styles/Coloured_Streets&zip=1";

    private static final Color CNEFE_BUTTON_YELLOW = new Color(242, 236, 200);
    private static final Color CNEFE_BUTTON_YELLOW_SELECTED = new Color(230, 216, 150);
    private static final Color CNEFE_BUTTON_BORDER = new Color(155, 150, 120);
    private static final Color PLUGIN_TOGGLE_BG = new Color(255, 244, 179);
    private static final Color PLUGIN_TOGGLE_FG = new Color(30, 30, 30);

    private static volatile boolean pluginEnabled = true;

    private static JCheckBoxMenuItem pluginToggleMenuItem;
    private static final List<JMenuItem> managedMenuItems = new ArrayList<>();
    private static final List<Action> toolbarActions = new ArrayList<>();
    private static boolean selectionListenerRegistered = false;
    private static boolean layerChangeListenerRegistered = false;

    private static final DataSelectionListener SELECTION_LISTENER = event ->
        SwingUtilities.invokeLater(CnefePlugin::refreshSelectionDependentActions);

    public CnefePlugin(PluginInformation info) {
        super(info);

        CnefePreferencesBackup.ensureBeforePluginBackup();
        CnefePreferencesBackup.writeLastStartupBackup();

        CnefeAutoUpdater.applyPendingUpdateOnStartup();

        OsmValidator.addTest(CnefeValidatorTest.class);
        OsmValidator.addTest(CnefePlaceValidatorTest.class);

        SwingUtilities.invokeLater(() -> {
            boolean initialPluginEnabled = resolveInitialPluginEnabledState();

            toolbarActions.clear();
            toolbarActions.addAll(Arrays.asList(
                CnefeSplitAction.getInstance(),
                CnefeMergeAction.getInstance(),
                CnefeNameOrganizerAction.getInstance(),
                CnefePostalCodeOrganizerAction.getInstance(),
                CnefeSelectionHighlightToggleAction.getInstance(),
                CnefeCopyNameFromBackgroundAction.getInstance(),
                CnefeOverpassDownloadAction.getInstance()
            ));

            managedMenuItems.clear();

            if (MainApplication.getMenu() != null && MainApplication.getMainFrame() != null) {
                JMenu cnefeMenu = new JMenu("CNEFE 2022");

                // 1. Submenus no topo da lista
                JMenu linksSubmenu = CnefeLinksMenuFactory.createLinksSubmenu();
                JMenu filterSubmenu = CnefeFilterManager.createShowOnlyFilterSubmenu();
                cnefeMenu.add(linksSubmenu);
                cnefeMenu.add(filterSubmenu);
                managedMenuItems.add(linksSubmenu);
                managedMenuItems.add(filterSubmenu);

                cnefeMenu.addSeparator();

                // 2. Toggle Ligar/Desligar plugin em destaque
                pluginToggleMenuItem = new JCheckBoxMenuItem("Ligar/Desligar plugin", initialPluginEnabled);
                stylePluginToggleMenuItem(pluginToggleMenuItem);
                pluginToggleMenuItem.addActionListener(e -> setPluginEnabled(pluginToggleMenuItem.isSelected()));
                cnefeMenu.add(pluginToggleMenuItem);

                cnefeMenu.addSeparator();

                // 3. Ações principais e toggles
                addManagedAction(cnefeMenu, CnefeSplitAction.getInstance());
                addManagedAction(cnefeMenu, CnefeMergeAction.getInstance());
                addManagedAction(cnefeMenu, CnefeNameOrganizerAction.getInstance());
                addManagedAction(cnefeMenu, CnefePostalCodeOrganizerAction.getInstance());
                addManagedAction(cnefeMenu, CnefeOverpassDownloadAction.getInstance());

                JCheckBoxMenuItem highlightItem = new JCheckBoxMenuItem(CnefeSelectionHighlightToggleAction.getInstance());
                cnefeMenu.add(highlightItem);
                managedMenuItems.add(highlightItem);

                JCheckBoxMenuItem copyNameItem = new JCheckBoxMenuItem(CnefeCopyNameFromBackgroundAction.getInstance());
                cnefeMenu.add(copyNameItem);
                managedMenuItems.add(copyNameItem);

                // 4. Seção final: Configurações junto com Sobre
                cnefeMenu.addSeparator();
                addManagedAction(cnefeMenu, CnefeConfigAction.getInstance());
                addManagedAction(cnefeMenu, CnefeAboutAction.getInstance());

                JMenuBar menuBar = MainApplication.getMainFrame().getJMenuBar();
                if (menuBar != null) {
                    int pos = Math.max(0, menuBar.getMenuCount() - 1);
                    menuBar.add(cnefeMenu, pos);
                }
            }

            registerSelectionListenerIfNeeded();

            MainApplication.addMapFrameListener((oldFrame, newFrame) -> {
                if (newFrame != null) {
                    SwingUtilities.invokeLater(() -> {
                        registerSelectionListenerIfNeeded();
                        CnefeCopyNameFromBackgroundAction.getInstance().forceState(false);
                        CnefeSelectionHighlightToggleAction.getInstance().forceState(false);
                        ensureColouredStreetsAvailableInactive();
                        applyPluginState(pluginEnabled);
                    });
                }
            });

            CnefePlaceLiveMonitor.getInstance().start();
            CnefeMapCssManager.installDefaultStyles();
            ensureColouredStreetsAvailableInactive();

            // Garante estado inicial limpo: toggles, seleção e IBGE:COD_UNICO_ENDERECO desligados
            forceCleanStartupStates();
            applyPluginState(initialPluginEnabled);

            // Reaplica após o JOSM terminar de montar janelas e camadas
            Timer settleTimer = new Timer(700, ev -> {
                registerSelectionListenerIfNeeded();
                ensureColouredStreetsAvailableInactive();
                refreshSelectionDependentActions();
                syncMenuItemsWithActions();
                if (pluginEnabled) {
                    applyYellowStyleToCnefeButtons(toolbarActions);
                }
                CnefePreferencesBackup.writeLastStartupBackup();
            });
            settleTimer.setRepeats(false);
            settleTimer.start();

            ensureCnefeImageryConfigured();
            CnefeAutoUpdater.checkForUpdatesAsync(false);
            CnefeMvtTokenSync.syncAsync(false);
        });
    }

    public static List<Action> getAllToolbarActions() {
        return new ArrayList<>(toolbarActions);
    }

    public static String getToolbarActionId(Action action) {
        return resolveToolbarActionId(action);
    }

    public static Set<String> getEnabledToolbarActionIds() {
        List<Action> all = getAllToolbarActions();
        Set<String> allIds = new LinkedHashSet<>();
        for (Action act : all) {
            String id = resolveToolbarActionId(act);
            if (id != null && !id.isBlank()) {
                allIds.add(id.trim());
            }
        }

        if (!Config.getPref().getKeySet().contains(PREF_TOOLBAR_ENABLED_IDS)) {
            return allIds;
        }

        List<String> saved = Config.getPref().getList(PREF_TOOLBAR_ENABLED_IDS, new ArrayList<>(allIds));
        Set<String> enabledSet = new LinkedHashSet<>();
        for (String item : saved) {
            if (item != null && allIds.contains(item.trim())) {
                enabledSet.add(item.trim());
            }
        }
        return enabledSet;
    }

    public static void setEnabledToolbarActionIds(Set<String> selectedIds) {
        List<String> ordered = new ArrayList<>();
        for (Action act : getAllToolbarActions()) {
            String id = resolveToolbarActionId(act);
            if (id != null && !id.isBlank()) {
                String trimmed = id.trim();
                if (selectedIds.contains(trimmed)) {
                    ordered.add(trimmed);
                }
            }
        }
        Config.getPref().putList(PREF_TOOLBAR_ENABLED_IDS, ordered);
        if (pluginEnabled) {
            applyPluginState(true);
        }
    }

    public static void resetToDefaultSettings() {
        Config.getPref().putDouble(CnefeConfigAction.PREF_DISTANCE, 30.0);
        Config.getPref().putDouble(CnefeConfigAction.PREF_PLACE_FAR_METERS, 3000.0);
        Config.getPref().putBoolean(CnefeConfigAction.PREF_PLACE_LIVE, true);
        Config.getPref().putBoolean(CnefeConfigAction.PREF_REQUIRE_IBGE_ON_102_103, true);
        Config.getPref().putBoolean(CnefeMvtTokenSync.PREF_MVT_AUTO_SYNC, true);
        Config.getPref().putBoolean(CnefeAutoUpdater.PREF_AUTO_UPDATE, true);
        Config.getPref().putBoolean(CnefeConfigAction.PREF_CHECK_DUPLICATE_IBGE, false);
        Config.getPref().put(CnefeConfigAction.PREF_MVT_URL, "");

        List<String> allIds = new ArrayList<>();
        for (Action act : getAllToolbarActions()) {
            String id = resolveToolbarActionId(act);
            if (id != null && !id.isBlank()) {
                allIds.add(id.trim());
            }
        }
        Config.getPref().putList(PREF_TOOLBAR_ENABLED_IDS, allIds);

        Config.getPref().putBoolean(PREF_PLUGIN_INITIALIZED, true);
        Config.getPref().putBoolean(PREF_PLUGIN_ENABLED, true);

        applyPluginState(true);
        refreshSelectionDependentActions();
        CnefeSplitAction.getInstance().refreshEnabledState();
        CnefeConflictPanel.getInstance().refreshState();
        CnefePlaceLiveMonitor.getInstance().syncLayers();
    }

    private static void forceCleanStartupStates() {
        CnefeCopyNameFromBackgroundAction.getInstance().forceState(false);
        CnefeSelectionHighlightToggleAction.getInstance().forceState(false);
        Config.getPref().putBoolean(CnefeConfigAction.PREF_CHECK_DUPLICATE_IBGE, false);
        disableSelectionDependentActions();
    }

    private static boolean resolveInitialPluginEnabledState() {
        boolean initialized = Config.getPref().getBoolean(PREF_PLUGIN_INITIALIZED, false);
        if (!initialized) {
            Config.getPref().putBoolean(PREF_PLUGIN_INITIALIZED, true);
            Config.getPref().putBoolean(PREF_PLUGIN_ENABLED, true);
            return true;
        }
        return Config.getPref().getBoolean(PREF_PLUGIN_ENABLED, true);
    }

    private static void ensureCnefeImageryConfigured() {
        try {
            String savedUrl = Config.getPref().get(CnefeConfigAction.PREF_MVT_URL, "").trim();
            String normalized = CnefeImageryManager.normalizeMvtUrl(savedUrl);
            if (!normalized.isEmpty() && CnefeImageryManager.isValidHttpUrl(normalized)) {
                CnefeImageryManager.syncImageryEntry(normalized, savedUrl);
            }
        } catch (Throwable t) {
            Logging.debug("CNEFE 2022: falha ao sincronizar entrada de imagem: " + t.getMessage());
        }
    }

    public static void ensureColouredStreetsAvailableInactive() {
        try {
            if (MapPaintStyles.getStyles() == null) {
                return;
            }

            for (StyleSource style : MapPaintStyles.getStyles().getStyleSources()) {
                if (style != null && isColouredStreetsStyle(style)) {
                    return;
                }
            }

            SourceEntry entry = new SourceEntry(
                SourceType.MAP_PAINT_STYLE,
                COLOURED_STREETS_URL,
                "Coloured_Streets",
                COLOURED_STREETS_NAME,
                false
            );
            MapPaintStyles.addStyle(entry);
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao adicionar Coloured Streets");
            Logging.warn(t);
        }
    }

    private static boolean isColouredStreetsStyle(StyleSource style) {
        String label = style.getDisplayString();
        String raw = style.toString();
        String url = style.url != null ? style.url : "";
        return (label != null && label.toLowerCase().contains("coloured streets"))
            || (raw != null && raw.toLowerCase().contains("coloured streets"))
            || (raw != null && raw.contains("Coloured_Streets"))
            || url.contains("Coloured_Streets");
    }

    private static void stylePluginToggleMenuItem(JCheckBoxMenuItem item) {
        if (item == null) {
            return;
        }
        item.setOpaque(true);
        item.setBackground(PLUGIN_TOGGLE_BG);
        item.setForeground(PLUGIN_TOGGLE_FG);
        item.setFont(item.getFont().deriveFont(Font.BOLD));
        item.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(CNEFE_BUTTON_BORDER, 1),
            BorderFactory.createEmptyBorder(3, 6, 3, 6)
        ));
    }

    public static boolean isPluginEnabled() {
        return pluginEnabled;
    }

    public static void setPluginEnabled(boolean enabled) {
        Config.getPref().putBoolean(PREF_PLUGIN_INITIALIZED, true);
        Config.getPref().putBoolean(PREF_PLUGIN_ENABLED, enabled);
        applyPluginState(enabled);
        if (enabled) {
            ensureCnefeImageryConfigured();
            CnefeMvtTokenSync.syncAsync(false);
        }
    }

    private static void applyPluginState(boolean enabled) {
        pluginEnabled = enabled;

        if (pluginToggleMenuItem != null && pluginToggleMenuItem.isSelected() != enabled) {
            pluginToggleMenuItem.setSelected(enabled);
        }

        CnefeCopyNameFromBackgroundAction.getInstance().forceState(false);
        CnefeSelectionHighlightToggleAction.getInstance().forceState(false);

        if (!enabled) {
            Config.getPref().putBoolean(CnefeConfigAction.PREF_CHECK_DUPLICATE_IBGE, false);
        }

        for (JMenuItem item : managedMenuItems) {
            if (item != null && item != pluginToggleMenuItem) {
                item.setEnabled(enabled);
            }
        }

        if (enabled) {
            if (MainApplication.getToolbar() != null) {
                Set<String> enabledIds = getEnabledToolbarActionIds();
                Set<String> allCnefeIds = getCnefeToolbarActionIds();
                Set<String> disabledCnefeIds = new LinkedHashSet<>(allCnefeIds);
                disabledCnefeIds.removeAll(enabledIds);

                for (Action act : toolbarActions) {
                    String id = resolveToolbarActionId(act);
                    if (id != null && enabledIds.contains(id.trim())) {
                        MainApplication.getToolbar().register(act);
                    }
                }
                removeSpecificCnefeIdsFromToolbar(disabledCnefeIds);
                ensureCnefeButtonsAfterUndoRedo(toolbarActions);
                MainApplication.getToolbar().refreshToolbarControl();
                applyYellowStyleToCnefeButtons(toolbarActions);
                SwingUtilities.invokeLater(() -> applyYellowStyleToCnefeButtons(toolbarActions));
                Timer yellowTimer = new Timer(250, ev -> applyYellowStyleToCnefeButtons(toolbarActions));
                yellowTimer.setRepeats(false);
                yellowTimer.start();
            }

            CnefeFilterManager.ensurePresetFiltersInstalled();
            CnefeMapCssManager.installDefaultStyles();
            ensureColouredStreetsAvailableInactive();
            refreshSelectionDependentActions();
        } else {
            removeCnefeButtonsFromToolbar();
            removeCnefeFilters();
            disableSelectionDependentActions();
        }

        syncMenuItemsWithActions();
        CnefeConflictPanel.getInstance().refreshState();
    }

    private static void syncMenuItemsWithActions() {
        for (JMenuItem item : managedMenuItems) {
            if (item == null || item == pluginToggleMenuItem) {
                continue;
            }
            if (!pluginEnabled) {
                item.setEnabled(false);
                continue;
            }
            Action act = item.getAction();
            if (act != null) {
                item.setEnabled(act.isEnabled());
            }
        }
    }

    private static void disableSelectionDependentActions() {
        CnefeSplitAction.getInstance().setEnabled(false);
        CnefeMergeAction.getInstance().setEnabled(false);
        CnefeNameOrganizerAction.getInstance().setEnabled(false);
        CnefePostalCodeOrganizerAction.getInstance().setEnabled(false);
    }

    public static void refreshSelectionDependentActions() {
        if (!pluginEnabled) {
            disableSelectionDependentActions();
            syncMenuItemsWithActions();
            return;
        }

        DataSet ds = MainApplication.getLayerManager() != null
            ? MainApplication.getLayerManager().getActiveDataSet()
            : null;
        Collection<OsmPrimitive> sel = (ds != null) ? ds.getSelected() : null;

        if (sel == null || sel.isEmpty()) {
            disableSelectionDependentActions();
            syncMenuItemsWithActions();
            return;
        }

        CnefeSplitAction.getInstance().refreshEnabledState();
        CnefeMergeAction.getInstance().setEnabled(isValidMergeSelection(sel));
        CnefeNameOrganizerAction.getInstance().setEnabled(isValidNameOrganizerSelection(sel));

        boolean validPostalCode = isValidPostalCodeOrganizerSelection(sel);
        CnefePostalCodeOrganizerAction.getInstance().setEnabled(validPostalCode);
        invokeZeroArgIfPresent(CnefePostalCodeOrganizerAction.getInstance(), "updateEnabledState");
        if (!validPostalCode) {
            CnefePostalCodeOrganizerAction.getInstance().setEnabled(false);
        }

        syncMenuItemsWithActions();
    }

    private static boolean isValidPostalCodeOrganizerSelection(Collection<OsmPrimitive> sel) {
        if (sel == null || sel.isEmpty()) {
            return false;
        }
        Set<String> identicalNames = new HashSet<>();
        for (OsmPrimitive p : sel) {
            if (!(p instanceof Way) || p.isDeleted()) {
                return false;
            }
            String highway = p.get("highway");
            String name = p.get("name");
            if (highway == null || highway.trim().isEmpty() || name == null || name.trim().isEmpty()) {
                return false;
            }
            identicalNames.add(name.trim());
        }
        return identicalNames.size() == 1;
    }

    private static boolean isValidMergeSelection(Collection<OsmPrimitive> sel) {
        if (sel == null || sel.size() != 2) {
            return false;
        }
        for (OsmPrimitive p : sel) {
            if (!(p instanceof Node) || p.isDeleted()) {
                return false;
            }
            List<OsmPrimitive> referrers = ((Node) p).getReferrers();
            if (referrers != null && !referrers.isEmpty()) {
                return false;
            }
        }
        return true;
    }

    private static boolean isValidNameOrganizerSelection(Collection<OsmPrimitive> sel) {
        if (sel == null || sel.isEmpty()) {
            return false;
        }
        Set<String> identicalNames = new HashSet<>();
        for (OsmPrimitive p : sel) {
            if (!(p instanceof Way) || p.isDeleted()) {
                return false;
            }
            String highway = p.get("highway");
            String name = p.get("name");
            if (highway == null || highway.trim().isEmpty() || name == null || name.trim().isEmpty()) {
                return false;
            }
            identicalNames.add(name.trim());
        }
        return identicalNames.size() == 1;
    }

    private static void registerSelectionListenerIfNeeded() {
        if (MainApplication.getLayerManager() == null) {
            return;
        }

        if (!selectionListenerRegistered) {
            selectionListenerRegistered = true;

            DataSet activeDs = MainApplication.getLayerManager().getActiveDataSet();
            if (activeDs != null) {
                activeDs.addSelectionListener(SELECTION_LISTENER);
            }

            MainApplication.getLayerManager().addActiveLayerChangeListener(new ActiveLayerChangeListener() {
                @Override
                public void activeOrEditLayerChanged(ActiveLayerChangeEvent e) {
                    DataSet oldDs = e != null && e.getPreviousDataSet() != null ? e.getPreviousDataSet() : null;
                    if (oldDs != null) {
                        oldDs.removeSelectionListener(SELECTION_LISTENER);
                    }
                    DataSet newDs = MainApplication.getLayerManager().getActiveDataSet();
                    if (newDs != null) {
                        newDs.removeSelectionListener(SELECTION_LISTENER);
                        newDs.addSelectionListener(SELECTION_LISTENER);
                    }
                    SwingUtilities.invokeLater(CnefePlugin::refreshSelectionDependentActions);
                }
            });
        }

        if (!layerChangeListenerRegistered) {
            layerChangeListenerRegistered = true;

            MainApplication.getLayerManager().addLayerChangeListener(new LayerChangeListener() {
                @Override
                public void layerAdded(LayerAddEvent e) {
                    if (!pluginEnabled || e == null || e.getAddedLayer() == null) {
                        return;
                    }
                    Layer added = e.getAddedLayer();
                    String layerName = added.getName() != null ? added.getName().trim() : "";
                    if (CnefeImageryManager.LAYER_NAME.equalsIgnoreCase(layerName)
                        || layerName.toLowerCase().contains("cnefe 2022")) {
                        SwingUtilities.invokeLater(CnefeMvtTokenSync::onCnefeLayerAdded);
                    }
                }

                @Override
                public void layerRemoving(LayerRemoveEvent e) {
                }

                @Override
                public void layerOrderChanged(LayerOrderChangeEvent e) {
                }
            });
        }
    }

    private static boolean hasSavedToolbarPreference() {
        if (Config.getPref() == null || Config.getPref().getKeySet() == null) {
            return false;
        }
        if (!Config.getPref().getKeySet().contains(PREF_TOOLBAR)) {
            return false;
        }
        List<String> existing = Config.getPref().getList(PREF_TOOLBAR, new ArrayList<>());
        return existing != null && !existing.isEmpty();
    }

    private static void removeSpecificCnefeIdsFromToolbar(Set<String> idsToRemove) {
        if (idsToRemove == null || idsToRemove.isEmpty()) {
            return;
        }
        try {
            if (hasSavedToolbarPreference()) {
                List<String> current = new ArrayList<>(
                    Config.getPref().getList(PREF_TOOLBAR, new ArrayList<>())
                );
                if (current.removeIf(item -> item != null && idsToRemove.contains(item.trim()))) {
                    Config.getPref().putList(PREF_TOOLBAR, current);
                }
            }
            if (MainApplication.getMainFrame() != null) {
                JToolBar toolBar = findMainToolBar(MainApplication.getMainFrame().getContentPane());
                if (toolBar != null) {
                    removeCnefeButtonsFromContainer(toolBar, idsToRemove);
                    toolBar.revalidate();
                    toolBar.repaint();
                }
            }
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao remover botões específicos do CNEFE: " + t.getMessage());
        }
    }

    private static void removeCnefeButtonsFromToolbar() {
        try {
            Set<String> cnefeIdSet = getCnefeToolbarActionIds();
            if (cnefeIdSet.isEmpty()) {
                return;
            }

            if (hasSavedToolbarPreference()) {
                List<String> current = new ArrayList<>(
                    Config.getPref().getList(PREF_TOOLBAR, new ArrayList<>())
                );
                boolean changed = current.removeIf(item ->
                    item != null && cnefeIdSet.contains(item.trim())
                );
                if (changed) {
                    Config.getPref().putList(PREF_TOOLBAR, current);
                }
            }

            if (MainApplication.getToolbar() != null) {
                MainApplication.getToolbar().refreshToolbarControl();
            }
            if (MainApplication.getMainFrame() != null) {
                JToolBar toolBar = findMainToolBar(MainApplication.getMainFrame().getContentPane());
                if (toolBar != null) {
                    removeCnefeButtonsFromContainer(toolBar, cnefeIdSet);
                    toolBar.revalidate();
                    toolBar.repaint();
                }
            }
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao remover botões da barra de ferramentas: " + t.getMessage());
        }
    }

    private static Set<String> getCnefeToolbarActionIds() {
        Set<String> ids = new LinkedHashSet<>();
        for (Action act : toolbarActions) {
            String id = resolveToolbarActionId(act);
            if (id != null && !id.isBlank()) {
                ids.add(id.trim());
            }
        }
        return ids;
    }

    private static void removeCnefeButtonsFromContainer(Container container, Set<String> targetIds) {
        Component[] components = container.getComponents();
        for (Component c : components) {
            if (c instanceof AbstractButton && isCnefeToolbarComponent(c, toolbarActions, targetIds)) {
                container.remove(c);
            } else if (c instanceof Container) {
                removeCnefeButtonsFromContainer((Container) c, targetIds);
            }
        }
    }

    private static void removeCnefeFilters() {
        try {
            CnefeFilterManager.disableAllFilters();
            invokeZeroArgIfPresent(CnefeFilterManager.class, "removePresetFilters");
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao remover filtros do CNEFE: " + t.getMessage());
        }
    }

    private static void invokeZeroArgIfPresent(Object target, String methodName) {
        if (target == null) {
            return;
        }
        try {
            Class<?> clazz = target instanceof Class<?> ? (Class<?>) target : target.getClass();
            Object instance = target instanceof Class<?> ? null : target;
            Method m = clazz.getDeclaredMethod(methodName);
            m.setAccessible(true);
            m.invoke(instance);
        } catch (NoSuchMethodException ignored) {
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao invocar " + methodName + ": " + t.getMessage());
        }
    }

    private static void addManagedAction(JMenu menu, Action action) {
        JMenuItem item = new JMenuItem(action);
        menu.add(item);
        managedMenuItems.add(item);
    }

    private static void ensureCnefeButtonsAfterUndoRedo(List<Action> cnefeActions) {
        try {
            Set<String> enabledIds = getEnabledToolbarActionIds();
            List<String> actionIds = new ArrayList<>();
            for (Action act : cnefeActions) {
                String id = resolveToolbarActionId(act);
                if (id != null && !id.isBlank() && enabledIds.contains(id.trim())) {
                    actionIds.add(id.trim());
                }
            }
            if (actionIds.isEmpty() || MainApplication.getToolbar() == null) {
                return;
            }

            if (!hasSavedToolbarPreference()) {
                int insertIdx = findInsertIndexAfterUndoRedoInGui();
                for (String id : actionIds) {
                    if (insertIdx >= 0) {
                        MainApplication.getToolbar().addCustomButton(id, insertIdx, false);
                        insertIdx++;
                    } else {
                        MainApplication.getToolbar().addCustomButton(id, -1, false);
                    }
                }
                return;
            }

            List<String> current = new ArrayList<>(
                Config.getPref().getList(PREF_TOOLBAR, new ArrayList<>())
            );

            Set<String> existingTrimmed = new HashSet<>();
            for (String item : current) {
                if (item != null) {
                    existingTrimmed.add(item.trim());
                }
            }

            List<String> missingIds = new ArrayList<>();
            for (String id : actionIds) {
                if (!existingTrimmed.contains(id)) {
                    missingIds.add(id);
                }
            }

            if (missingIds.isEmpty()) {
                return;
            }

            int insertIdx = current.size();
            for (int i = 0; i < current.size(); i++) {
                String entry = current.get(i) != null ? current.get(i).trim() : "";
                if ("redo".equalsIgnoreCase(entry)) {
                    insertIdx = i + 1;
                    break;
                }
                if ("undo".equalsIgnoreCase(entry) && insertIdx == current.size()) {
                    insertIdx = i + 1;
                }
            }

            List<String> toInsert = new ArrayList<>();
            if (insertIdx > 0 && !"|".equals(current.get(insertIdx - 1).trim())) {
                toInsert.add("|");
            }
            toInsert.addAll(missingIds);
            if (insertIdx < current.size() && !"|".equals(current.get(insertIdx).trim())) {
                toInsert.add("|");
            }

            current.addAll(insertIdx, toInsert);
            Config.getPref().putList(PREF_TOOLBAR, current);
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao posicionar botões na barra de ferramentas: " + t.getMessage());
        }
    }

private static int findInsertIndexAfterUndoRedoInGui() {
        try {
            if (MainApplication.getMainFrame() == null) {
                return -1;
            }
            JToolBar toolBar = findMainToolBar(MainApplication.getMainFrame().getContentPane());
            if (toolBar == null) {
                return -1;
            }
            Component[] comps = toolBar.getComponents();
            int undoIdx = -1;
            for (int i = 0; i < comps.length; i++) {
                if (comps[i] instanceof AbstractButton) {
                    Action act = ((AbstractButton) comps[i]).getAction();
                    if (act != null) {
                        Object tb = act.getValue("toolbar");
                        String id = tb != null ? tb.toString().trim() : "";
                        if ("redo".equalsIgnoreCase(id)) {
                            return i + 1;
                        }
                        if ("undo".equalsIgnoreCase(id)) {
                            undoIdx = i + 1;
                        }
                    }
                }
            }
            return undoIdx;
        } catch (Throwable t) {
            return -1;
        }
    }

    private static void applyYellowStyleToCnefeButtons(List<Action> cnefeActions) {
        try {
            if (!pluginEnabled || MainApplication.getMainFrame() == null || MainApplication.getToolbar() == null) {
                return;
            }

            Set<String> targetIds = new LinkedHashSet<>();
            for (Action act : cnefeActions) {
                String id = resolveToolbarActionId(act);
                if (id != null && !id.isBlank()) {
                    targetIds.add(id.trim());
                }
            }
            if (targetIds.isEmpty()) {
                return;
            }

            JToolBar toolBar = findMainToolBar(MainApplication.getMainFrame().getContentPane());
            if (toolBar == null) {
                return;
            }

            styleButtonsInContainer(toolBar, cnefeActions, targetIds);

            if (!Boolean.TRUE.equals(toolBar.getClientProperty("cnefe.container.listener"))) {
                toolBar.putClientProperty("cnefe.container.listener", Boolean.TRUE);
                toolBar.addContainerListener(new ContainerAdapter() {
                    @Override
                    public void componentAdded(ContainerEvent e) {
                        if (pluginEnabled) {
                            SwingUtilities.invokeLater(() -> styleButtonsInContainer(toolBar, cnefeActions, targetIds));
                        }
                    }
                });
            }

            toolBar.revalidate();
            toolBar.repaint();
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao aplicar cor amarela nos botões: " + t.getMessage());
        }
    }

    private static void styleButtonsInContainer(Container container, List<Action> cnefeActions, Set<String> targetIds) {
        for (Component c : container.getComponents()) {
            if (c instanceof AbstractButton && isCnefeToolbarComponent(c, cnefeActions, targetIds)) {
                decorateButtonYellow((AbstractButton) c);
            } else if (c instanceof Container) {
                styleButtonsInContainer((Container) c, cnefeActions, targetIds);
            }
        }
    }

    private static void decorateButtonYellow(AbstractButton btn) {
        Color activeColor = btn.isSelected() ? CNEFE_BUTTON_YELLOW_SELECTED : CNEFE_BUTTON_YELLOW;
        btn.setOpaque(true);
        btn.setContentAreaFilled(true);
        btn.setBackground(activeColor);
        btn.putClientProperty("JButton.backgroundColor", activeColor);
        btn.putClientProperty("FlatLaf.style", "background:" + toHex(activeColor));

        if (!Boolean.TRUE.equals(btn.getClientProperty(STYLED_CLIENT_PROP))) {
            btn.putClientProperty(STYLED_CLIENT_PROP, Boolean.TRUE);
            btn.setBorder(BorderFactory.createCompoundBorder(
                BorderFactory.createLineBorder(CNEFE_BUTTON_BORDER, 1),
                BorderFactory.createEmptyBorder(2, 3, 2, 3)
            ));
            btn.addChangeListener(e -> {
                Color c = btn.isSelected() ? CNEFE_BUTTON_YELLOW_SELECTED : CNEFE_BUTTON_YELLOW;
                btn.setOpaque(true);
                btn.setContentAreaFilled(true);
                btn.setBackground(c);
                btn.putClientProperty("JButton.backgroundColor", c);
                btn.putClientProperty("FlatLaf.style", "background:" + toHex(c));
                btn.repaint();
            });
        }
        btn.revalidate();
        btn.repaint();
    }

    private static String toHex(Color color) {
        return String.format("#%02X%02X%02X", color.getRed(), color.getGreen(), color.getBlue());
    }

    private static JToolBar findMainToolBar(Component root) {
        if (root == null) {
            return null;
        }
        if (root instanceof JToolBar) {
            return (JToolBar) root;
        }
        if (root instanceof Container) {
            for (Component child : ((Container) root).getComponents()) {
                JToolBar found = findMainToolBar(child);
                if (found != null) {
                    return found;
                }
            }
        }
        return null;
    }

    private static boolean isCnefeToolbarComponent(Component c, List<Action> cnefeActions, Set<String> targetIds) {
        if (c == null) {
            return false;
        }
        if (c instanceof AbstractButton) {
            Action act = ((AbstractButton) c).getAction();
            if (act != null) {
                if (cnefeActions.contains(act)) {
                    return true;
                }
                Object tbVal = act.getValue("toolbar");
                if (tbVal != null && targetIds.contains(tbVal.toString().trim())) {
                    return true;
                }
            }
        }
        return false;
    }

    private static String resolveToolbarActionId(Action action) {
        if (action == null) {
            return null;
        }
        Object toolbarName = action.getValue("toolbar");
        if (toolbarName != null && !toolbarName.toString().isBlank()) {
            return toolbarName.toString().trim();
        }
        return null;
    }
}
