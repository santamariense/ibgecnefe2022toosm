package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.ToggleAction;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.Shortcut;

import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;

public class CnefeSelectionHighlightToggleAction extends ToggleAction {

    private static final String PREF_KEY = "cnefe.selectionHighlight.enabled";
    private static final CnefeSelectionHighlightToggleAction INSTANCE = new CnefeSelectionHighlightToggleAction();

    private CnefeSelectionHighlightToggleAction() {
        super(
            "Destacar selecionados automaticamente",
            "highlight_selection",
            "Ativa ou desativa automaticamente o estilo \"CNEFE - Destaca selecionados, esmaece os demais\" quando há objetos selecionados",
            Shortcut.registerShortcut(
                "cnefe:toggleSelectionHighlight",
                "CNEFE: Destacar selecionados automaticamente",
                KeyEvent.VK_UNDEFINED,
                Shortcut.NONE
            ),
            true
        );

        boolean initialEnabled = Config.getPref().getBoolean(PREF_KEY, true);
        setSelected(initialEnabled);
        notifySelectedState();
        CnefeSelectionHighlightManager.getInstance().setEnabled(initialEnabled);
    }

    public static CnefeSelectionHighlightToggleAction getInstance() {
        return INSTANCE;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        toggleSelectedState(e);
        boolean enabled = isSelected();
        Config.getPref().putBoolean(PREF_KEY, enabled);
        notifySelectedState();
        CnefeSelectionHighlightManager.getInstance().setEnabled(enabled);
    }
}
