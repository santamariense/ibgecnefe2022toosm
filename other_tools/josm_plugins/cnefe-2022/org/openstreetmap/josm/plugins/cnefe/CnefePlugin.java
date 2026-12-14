package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.validation.OsmValidator;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.MainMenu;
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
import javax.swing.JToolBar;
import javax.swing.SwingUtilities;
import java.awt.Color;
import java.awt.Component;
import java.awt.Container;
import java.awt.event.ContainerAdapter;
import java.awt.event.ContainerEvent;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

public class CnefePlugin extends Plugin {

    private static final String PREF_TOOLBAR = "toolbar";
    private static final String STYLED_CLIENT_PROP = "cnefe.yellow.styled";
    private static final Color CNEFE_BUTTON_YELLOW = new Color(242, 236, 200);
    private static final Color CNEFE_BUTTON_YELLOW_SELECTED = new Color(230, 216, 150);
    private static final Color CNEFE_BUTTON_BORDER = new Color(155, 150, 120);

    public CnefePlugin(PluginInformation info) {
        super(info);

        // Aplica .jar pendente baixado anteriormente antes de prosseguir
        CnefeAutoUpdater.applyPendingUpdateOnStartup();

        // Registra os testes no Validador do JOSM
        OsmValidator.addTest(CnefeValidatorTest.class);
        OsmValidator.addTest(CnefePlaceValidatorTest.class);

        // Inicializa a interface e os serviços em segundo plano na thread do Swing
        SwingUtilities.invokeLater(() -> {
            List<Action> cnefeToolbarActions = Arrays.asList(
                CnefeSplitAction.getInstance(),
                CnefeMergeAction.getInstance(),
                CnefeNameOrganizerAction.getInstance(),
                CnefePostalCodeOrganizerAction.getInstance(),
                CnefeSelectionHighlightToggleAction.getInstance(),
                CnefeCopyNameFromBackgroundAction.getInstance(),
                CnefeOverpassDownloadAction.getInstance()
            );

            if (MainApplication.getMenu() != null && MainApplication.getMainFrame() != null) {
                JMenu cnefeMenu = new JMenu("CNEFE 2022");

                MainMenu.add(cnefeMenu, CnefeSplitAction.getInstance());
                MainMenu.add(cnefeMenu, CnefeMergeAction.getInstance());
                MainMenu.add(cnefeMenu, CnefeNameOrganizerAction.getInstance());
                MainMenu.add(cnefeMenu, CnefePostalCodeOrganizerAction.getInstance());
                cnefeMenu.add(new JCheckBoxMenuItem(CnefeSelectionHighlightToggleAction.getInstance()));
                MainMenu.add(cnefeMenu, CnefeOverpassDownloadAction.getInstance());
                cnefeMenu.add(new JCheckBoxMenuItem(CnefeCopyNameFromBackgroundAction.getInstance()));
                MainMenu.add(cnefeMenu, CnefeConfigAction.getInstance());

                cnefeMenu.addSeparator();
                cnefeMenu.add(CnefeLinksMenuFactory.createLinksSubmenu());
                cnefeMenu.add(CnefeFilterManager.createShowOnlyFilterSubmenu());

                cnefeMenu.addSeparator();
                MainMenu.add(cnefeMenu, CnefeAboutAction.getInstance());

                JMenuBar menuBar = MainApplication.getMainFrame().getJMenuBar();
                if (menuBar != null) {
                    int pos = Math.max(0, menuBar.getMenuCount() - 1);
                    menuBar.add(cnefeMenu, pos);
                }
            }

            if (MainApplication.getToolbar() != null) {
                for (Action act : cnefeToolbarActions) {
                    MainApplication.getToolbar().register(act);
                }
                ensureCnefeButtonsAfterUndoRedo(cnefeToolbarActions);
                MainApplication.getToolbar().refreshToolbarControl();
                applyYellowStyleToCnefeButtons(cnefeToolbarActions);
                SwingUtilities.invokeLater(() -> applyYellowStyleToCnefeButtons(cnefeToolbarActions));
            }

            MainApplication.addMapFrameListener((oldFrame, newFrame) -> {
                if (newFrame != null) {
                    SwingUtilities.invokeLater(() -> {
                        CnefeCopyNameFromBackgroundAction.getInstance()
                            .applyModeState(CnefeCopyNameFromBackgroundAction.getInstance().isSelected());
                        applyYellowStyleToCnefeButtons(cnefeToolbarActions);
                    });
                }
            });

            CnefeSplitAction.getInstance().refreshEnabledState();
            CnefeConflictPanel.getInstance().refreshState();
            CnefePlaceLiveMonitor.getInstance().start();
            CnefeFilterManager.ensurePresetFiltersInstalled();

            // Instala os estilos .mapcss de mapcss_files/ como desativados no menu do JOSM
            CnefeMapCssManager.installDefaultStyles();

            // Inicializa o destaque automático de seleção conforme preferência salva (toggle no menu/barra)
            CnefeSelectionHighlightToggleAction.getInstance();

            // Sincroniza cursor/listener inicial caso o mapa já esteja disponível
            CnefeCopyNameFromBackgroundAction.getInstance()
                .applyModeState(CnefeCopyNameFromBackgroundAction.getInstance().isSelected());

            // Verifica atualização em segundo plano (se habilitado nas configurações)
            CnefeAutoUpdater.checkForUpdatesAsync(false);

            // Sincroniza token MVT automaticamente ao iniciar o JOSM (se habilitado nas configurações)
            CnefeMvtTokenSync.syncAsync(false);
        });
    }

    private static void ensureCnefeButtonsAfterUndoRedo(List<Action> cnefeActions) {
        try {
            List<String> actionIds = new ArrayList<>();
            for (Action act : cnefeActions) {
                String id = resolveToolbarActionId(act);
                if (id != null && !id.isBlank()) {
                    actionIds.add(id);
                }
            }
            if (actionIds.isEmpty()) {
                return;
            }

            Set<String> cnefeIdSet = new LinkedHashSet<>(actionIds);
            List<String> current = new ArrayList<>(
                Config.getPref().getList(PREF_TOOLBAR, new ArrayList<>())
            );

            // Remove ocorrências anteriores dos botões do CNEFE para evitar duplicatas
            // e reposicionar o bloco inteiro em sequência
            current.removeIf(item -> item != null && cnefeIdSet.contains(item.trim()));

            int insertIdx = current.size();
            for (int i = 0; i < current.size(); i++) {
                String entry = current.get(i) != null ? current.get(i).trim() : "";
                if ("redo".equalsIgnoreCase(entry)) {
                    insertIdx = i + 1;
                    break;
                }
                if ("undo".equalsIgnoreCase(entry)) {
                    insertIdx = i + 1;
                }
            }

            List<String> groupToInsert = new ArrayList<>();
            groupToInsert.add("|");
            groupToInsert.addAll(actionIds);
            groupToInsert.add("|");

            current.addAll(insertIdx, groupToInsert);

            // Limpa separadores duplicados consecutivos
            List<String> cleaned = new ArrayList<>();
            for (String item : current) {
                if (item == null) {
                    continue;
                }
                String trimmed = item.trim();
                if ("|".equals(trimmed) && !cleaned.isEmpty() && "|".equals(cleaned.get(cleaned.size() - 1))) {
                    continue;
                }
                cleaned.add(trimmed);
            }

            Config.getPref().putList(PREF_TOOLBAR, cleaned);
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao posicionar botões na barra de ferramentas: " + t.getMessage());
        }
    }

    private static void applyYellowStyleToCnefeButtons(List<Action> cnefeActions) {
        try {
            if (MainApplication.getMainFrame() == null || MainApplication.getToolbar() == null) {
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
                        SwingUtilities.invokeLater(() -> styleButtonsInContainer(toolBar, cnefeActions, targetIds));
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

        if (!Boolean.TRUE.equals(btn.getClientProperty(STYLED_CLIENT_PROP))) {
            btn.putClientProperty(STYLED_CLIENT_PROP, Boolean.TRUE);
            btn.setBorder(BorderFactory.createCompoundBorder(
                BorderFactory.createLineBorder(CNEFE_BUTTON_BORDER, 1),
                BorderFactory.createEmptyBorder(2, 3, 2, 3)
            ));
            btn.addChangeListener(e -> {
                Color c = btn.isSelected() ? CNEFE_BUTTON_YELLOW_SELECTED : CNEFE_BUTTON_YELLOW;
                btn.setBackground(c);
                btn.putClientProperty("JButton.backgroundColor", c);
                btn.repaint();
            });
        }
        btn.repaint();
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
