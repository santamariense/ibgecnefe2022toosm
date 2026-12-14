package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.command.*;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Relation;
import org.openstreetmap.josm.data.UndoRedoHandler;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.tools.Shortcut;

import javax.swing.*;
import java.awt.*;
import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;
import java.util.*;
import java.util.List;

public class CnefeMergeAction extends JosmAction {
    private static final CnefeMergeAction INSTANCE = new CnefeMergeAction();

    private CnefeMergeAction() {
        super(
            "Mesclar preservando ID mais antigo",
            "merge",
            "Mescla dois objetos selecionados preservando o mais antigo com base no ID",
            Shortcut.registerShortcut(
                "cnefe:merge",
                "CNEFE: Mesclar Mais Antigo",
                KeyEvent.VK_M,
                Shortcut.ALT_CTRL
            ),
            true,          // registerInToolbar
            "cnefe-merge", // toolbarId
            true           // installAdapters
        );
    }

    public static CnefeMergeAction getInstance() {
        return INSTANCE;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        List<OsmPrimitive> selection = getSelectedOsmPrimitives();
        if (selection.size() != 2) return;

        OsmPrimitive p1 = selection.get(0);
        OsmPrimitive p2 = selection.get(1);

        if (p1.getClass() != p2.getClass()) {
            JOptionPane.showMessageDialog(
                MainApplication.getMainFrame(),
                "A mesclagem automática só é permitida entre objetos do mesmo tipo (Node com Node ou Way com Way).",
                "CNEFE - Tipos Incompatíveis",
                JOptionPane.WARNING_MESSAGE
            );
            return;
        }

        if (p1 instanceof Relation) {
            JOptionPane.showMessageDialog(
                MainApplication.getMainFrame(),
                "A mesclagem automática de Relações não é suportada por segurança estrutural.",
                "CNEFE - Operação Não Suportada",
                JOptionPane.WARNING_MESSAGE
            );
            return;
        }

        OsmPrimitive survivor = selectSurvivor(p1, p2);
        OsmPrimitive absorbed = (survivor == p1) ? p2 : p1;

        Map<String, String> conflictingKeys = new LinkedHashMap<>();
        Map<String, String> newKeys = new LinkedHashMap<>();

        for (String key : absorbed.keySet()) {
            String valAbsorbed = absorbed.get(key);
            if (!survivor.hasKey(key)) {
                newKeys.put(key, valAbsorbed);
            } else {
                String valSurvivor = survivor.get(key);
                if (valSurvivor != null && !valSurvivor.equals(valAbsorbed)) {
                    conflictingKeys.put(key, valAbsorbed);
                }
            }
        }

        Map<String, String> resolvedConflicts = new LinkedHashMap<>();
        if (!conflictingKeys.isEmpty()) {
            boolean success = showConflictResolutionDialog(survivor, absorbed, conflictingKeys, resolvedConflicts);
            if (!success) return;
        }

        List<Command> cmds = new ArrayList<>();

        for (Map.Entry<String, String> entry : newKeys.entrySet()) {
            cmds.add(new ChangePropertyCommand(survivor, entry.getKey(), entry.getValue()));
        }

        for (Map.Entry<String, String> entry : resolvedConflicts.entrySet()) {
            String key = entry.getKey();
            String resolvedVal = entry.getValue();
            if (resolvedVal == null) {
                cmds.add(new ChangePropertyCommand(survivor, key, null));
            } else {
                cmds.add(new ChangePropertyCommand(survivor, key, resolvedVal));
            }
        }

        cmds.add(new DeleteCommand(absorbed));

        SequenceCommand finalCommand = new SequenceCommand(
            String.format("CNEFE: Mesclar #%d em #%d (Preservando mais antigo)", absorbed.getId(), survivor.getId()),
            cmds
        );

        UndoRedoHandler.getInstance().add(finalCommand);
    }

    private boolean showConflictResolutionDialog(OsmPrimitive survivor, OsmPrimitive absorbed,
                                                  Map<String, String> conflicts,
                                                  Map<String, String> resolvedOut) {
        JPanel panel = new JPanel(new GridBagLayout());
        GridBagConstraints gbc = new GridBagConstraints();
        gbc.insets = new Insets(4, 6, 4, 6);
        gbc.anchor = GridBagConstraints.WEST;
        gbc.fill = GridBagConstraints.HORIZONTAL;

        // Cabeçalho explicativo
        gbc.gridx = 0;
        gbc.gridy = 0;
        gbc.gridwidth = 2;
        panel.add(new JLabel(String.format("<html><b>Conflito de tags entre Antigo (#%d) e Novo (#%d):</b><br>Selecione o valor desejado para cada tag:</html>", survivor.getId(), absorbed.getId())), gbc);

        gbc.gridy = 1;
        panel.add(Box.createVerticalStrut(8), gbc);

        Map<String, JComboBox<String>> selectors = new LinkedHashMap<>();
        int rowIdx = 2;

        for (Map.Entry<String, String> entry : conflicts.entrySet()) {
            String key = entry.getKey();
            String valSurvivor = survivor.get(key);
            String valAbsorbed = entry.getValue();

            // Rótulo da Chave
            gbc.gridx = 0;
            gbc.gridy = rowIdx;
            gbc.gridwidth = 1;
            gbc.weightx = 0.0;
            panel.add(new JLabel(key + ":"), gbc);

            // Seletor com os valores diretos
            gbc.gridx = 1;
            gbc.weightx = 1.0;
            String[] options = {
                valSurvivor,
                valAbsorbed,
                valSurvivor + ";" + valAbsorbed,
                "<Excluir tag>"
            };

            JComboBox<String> combo = new JComboBox<>(options);
            selectors.put(key, combo);
            panel.add(combo, gbc);

            rowIdx++;
        }

        // ScrollPane apenas vertical caso haja muitas tags conflitantes
        JScrollPane scrollPane = new JScrollPane(panel);
        scrollPane.setHorizontalScrollBarPolicy(JScrollPane.HORIZONTAL_SCROLLBAR_NEVER);
        scrollPane.setPreferredSize(new Dimension(500, 260));
        scrollPane.setBorder(BorderFactory.createEmptyBorder());

        int result = JOptionPane.showConfirmDialog(
            MainApplication.getMainFrame(),
            scrollPane,
            "CNEFE - Resolução de Conflitos de Tags",
            JOptionPane.OK_CANCEL_OPTION,
            JOptionPane.QUESTION_MESSAGE
        );

        if (result != JOptionPane.OK_OPTION) {
            return false;
        }

        for (Map.Entry<String, JComboBox<String>> entry : selectors.entrySet()) {
            String key = entry.getKey();
            int selectedIdx = entry.getValue().getSelectedIndex();
            String valSurvivor = survivor.get(key);
            String valAbsorbed = conflicts.get(key);

            String finalVal = null;
            switch (selectedIdx) {
                case 0:
                    finalVal = valSurvivor;
                    break;
                case 1:
                    finalVal = valAbsorbed;
                    break;
                case 2:
                    finalVal = valSurvivor + ";" + valAbsorbed;
                    break;
                case 3:
                    finalVal = null;
                    break;
            }
            resolvedOut.put(key, finalVal);
        }

        return true;
    }

    @Override
    protected void updateEnabledState(Collection<? extends OsmPrimitive> selection) {
        if (selection == null || selection.size() != 2) {
            setEnabled(false);
            return;
        }
        Iterator<? extends OsmPrimitive> it = selection.iterator();
        OsmPrimitive p1 = it.next();
        OsmPrimitive p2 = it.next();

        boolean enabled = (p1.getClass() == p2.getClass()) && !(p1 instanceof Relation);
        setEnabled(enabled);
    }

    private OsmPrimitive selectSurvivor(OsmPrimitive p1, OsmPrimitive p2) {
        long id1 = p1.getId();
        long id2 = p2.getId();

        boolean p1IsNew = p1.isNew();
        boolean p2IsNew = p2.isNew();

        if (p1IsNew && !p2IsNew) return p2;
        if (!p1IsNew && p2IsNew) return p1;

        return (id1 <= id2) ? p1 : p2;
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
