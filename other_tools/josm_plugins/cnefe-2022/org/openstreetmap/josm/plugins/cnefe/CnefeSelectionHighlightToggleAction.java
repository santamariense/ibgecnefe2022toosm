package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.ToggleAction;
import org.openstreetmap.josm.tools.Shortcut;

import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;

public class CnefeSelectionHighlightToggleAction extends ToggleAction {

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

        // Sempre inicia desligado ao abrir/religar o JOSM
        forceState(false);
    }

    public static CnefeSelectionHighlightToggleAction getInstance() {
        return INSTANCE;
    }

    public void forceState(boolean enabled) {
        boolean effective = enabled && CnefePlugin.isPluginEnabled();
        setSelected(effective);
        notifySelectedState();
        CnefeSelectionHighlightManager.getInstance().setEnabled(effective);
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        if (!CnefePlugin.isPluginEnabled()) {
            forceState(false);
            return;
        }
        toggleSelectedState(e);
        boolean enabled = isSelected();
        notifySelectedState();
        CnefeSelectionHighlightManager.getInstance().setEnabled(enabled);
    }
}
