package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.Shortcut;

import javax.swing.JOptionPane;
import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;

public class CnefeSplitAction extends JosmAction {
    private static final CnefeSplitAction INSTANCE = new CnefeSplitAction();

    private CnefeSplitAction() {
        super(
            "Resolver IBGE:COD_UNICO_ENDERECO duplicado",
            "cue",       // Nome do ícone (procura por images/cue.png no JAR)
            "Resolve a sobreposição de códigos IBGE entre dois objetos selecionados",
            Shortcut.registerShortcut(
                "cnefe:split",
                "CNEFE: Resolver IDs",
                KeyEvent.VK_W,
                Shortcut.ALT_CTRL
            ),
            true,          // registerInToolbar
            "cnefe-split", // toolbarId
            true           // installAdapters
        );
        setEnabled(false);
    }

    public static CnefeSplitAction getInstance() {
        return INSTANCE;
    }

    private boolean isDuplicateIbgeEnabled() {
        return Config.getPref().getBoolean(CnefeConfigAction.PREF_CHECK_DUPLICATE_IBGE, false);
    }

    public void refreshEnabledState() {
        updateEnabledState(getSelectedOsmPrimitives());
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        if (!isDuplicateIbgeEnabled()) {
            JOptionPane.showMessageDialog(
                MainApplication.getMainFrame(),
                "Esta funcionalidade está desativada por padrão nas configurações do CNEFE 2022.",
                "CNEFE - Funcionalidade Desativada",
                JOptionPane.INFORMATION_MESSAGE
            );
            return;
        }

        List<OsmPrimitive> primitives = getSelectedOsmPrimitives();
        if (primitives.size() != 2) return;

        OsmPrimitive p1 = primitives.get(0);
        OsmPrimitive p2 = primitives.get(1);

        Set<Long> codes1 = expandIbgeToNumbers(getIbgeValue(p1));
        Set<Long> codes2 = expandIbgeToNumbers(getIbgeValue(p2));

        Set<Long> conflictingCodes = new TreeSet<>(codes1);
        conflictingCodes.retainAll(codes2);

        if (conflictingCodes.isEmpty()) {
            JOptionPane.showMessageDialog(
                MainApplication.getMainFrame(),
                "Não há conflito de IDs IBGE entre os dois objetos selecionados.",
                "CNEFE - Sem Conflito",
                JOptionPane.WARNING_MESSAGE
            );
            return;
        }

        CnefeSplitDialog dialog = new CnefeSplitDialog(p1, p2);
        dialog.setVisible(true);
    }

    @Override
    protected void updateEnabledState(Collection<? extends OsmPrimitive> selection) {
        if (!isDuplicateIbgeEnabled() || selection == null || selection.size() != 2) {
            setEnabled(false);
            return;
        }

        List<OsmPrimitive> primitives = new ArrayList<>();
        for (Object obj : selection) {
            if (obj instanceof OsmPrimitive) {
                primitives.add((OsmPrimitive) obj);
            }
        }

        if (primitives.size() != 2) {
            setEnabled(false);
            return;
        }

        Set<Long> codes1 = expandIbgeToNumbers(getIbgeValue(primitives.get(0)));
        Set<Long> codes2 = expandIbgeToNumbers(getIbgeValue(primitives.get(1)));

        codes1.retainAll(codes2);

        setEnabled(!codes1.isEmpty());
    }

    private String getIbgeValue(OsmPrimitive p) {
        String v = p.get("IBGE:COD_UNICO_ENDERECO");
        if (v == null || v.trim().isEmpty()) v = p.get("IBGE:CODIGO_UNICO_ENDERECO");
        return v != null ? v : "";
    }

    private Set<Long> expandIbgeToNumbers(String raw) {
        Set<Long> set = new TreeSet<>();
        if (raw == null || raw.isEmpty()) return set;
        for (String part : raw.split(";")) {
            part = part.trim();
            if (part.contains("-")) {
                String[] range = part.split("-");
                try {
                    long start = Long.parseLong(range[0].trim());
                    long end = Long.parseLong(range[1].trim());
                    if (start <= end && (end - start) <= 10000) {
                        for (long l = start; l <= end; l++) set.add(l);
                    }
                } catch (Exception ignored) {}
            } else {
                try {
                    set.add(Long.parseLong(part));
                } catch (Exception ignored) {}
            }
        }
        return set;
    }

    private List<OsmPrimitive> getSelectedOsmPrimitives() {
        List<OsmPrimitive> list = new ArrayList<>();
        if (MainApplication.getLayerManager().getActiveData() != null) {
            for (Object obj : MainApplication.getLayerManager().getActiveData().getSelected()) {
                if (obj instanceof OsmPrimitive) {
                    list.add((OsmPrimitive) obj);
                }
            }
        }
        return list;
    }
}
