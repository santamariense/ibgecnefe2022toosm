package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.event.SelectionEventManager;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.spi.preferences.Config;

import javax.swing.JButton;
import javax.swing.JPanel;
import java.awt.BorderLayout;
import java.awt.event.ActionEvent;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;

public class CnefeConflictPanel extends JPanel {
    private static CnefeConflictPanel instance;
    private final JButton resolveButton;

    public CnefeConflictPanel() {
        super(new BorderLayout());

        resolveButton = new JButton("Resolver Conflito de ID");
        resolveButton.setEnabled(false);
        resolveButton.addActionListener((ActionEvent e) -> openResolutionDialog());

        add(resolveButton, BorderLayout.CENTER);

        // Ouve a seleção do JOSM em tempo real
        SelectionEventManager.getInstance().addSelectionListener(events -> {
            updateButtonState(getSelectedOsmPrimitives());
        });
    }

    public static synchronized CnefeConflictPanel getInstance() {
        if (instance == null) {
            instance = new CnefeConflictPanel();
        }
        return instance;
    }

    public void refreshState() {
        updateButtonState(getSelectedOsmPrimitives());
    }

    private void updateButtonState(Collection<? extends OsmPrimitive> selection) {
        boolean checkDuplicateIbge = Config.getPref().getBoolean(CnefeConfigAction.PREF_CHECK_DUPLICATE_IBGE, false);
        if (!checkDuplicateIbge || selection == null || selection.size() != 2) {
            resolveButton.setEnabled(false);
            return;
        }

        List<OsmPrimitive> primitives = new ArrayList<>(selection);
        if (primitives.size() != 2) {
            resolveButton.setEnabled(false);
            return;
        }

        Set<Long> codes1 = expandIbgeToNumbers(getIbgeValue(primitives.get(0)));
        Set<Long> codes2 = expandIbgeToNumbers(getIbgeValue(primitives.get(1)));

        codes1.retainAll(codes2);

        // Ativa o botão apenas se houver intersecção válida entre os IDs CNEFE dos 2 objetos
        resolveButton.setEnabled(!codes1.isEmpty());
    }

    private void openResolutionDialog() {
        List<OsmPrimitive> primitives = getSelectedOsmPrimitives();
        if (primitives.size() == 2) {
            CnefeSplitDialog dialog = new CnefeSplitDialog(primitives.get(0), primitives.get(1));
            dialog.setVisible(true);
        }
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
