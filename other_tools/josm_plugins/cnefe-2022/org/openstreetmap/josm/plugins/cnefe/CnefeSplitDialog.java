package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.command.ChangePropertyCommand;
import org.openstreetmap.josm.command.Command;
import org.openstreetmap.josm.command.SequenceCommand;
import org.openstreetmap.josm.data.UndoRedoHandler;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Relation;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.gui.MainApplication;

import javax.swing.*;
import javax.swing.table.DefaultTableCellRenderer;
import javax.swing.table.DefaultTableModel;
import java.awt.*;
import java.util.*;
import java.util.List;

public class CnefeSplitDialog extends JDialog {
    private final OsmPrimitive obj1;
    private final OsmPrimitive obj2;
    private JTable comparisonTable;
    private DefaultTableModel tableModel;
    
    private JButton btnChooseObj1;
    private JButton btnChooseObj2;
    private int selectedTarget = 1; 

    private Set<Long> codes1;
    private Set<Long> codes2;
    private Set<Long> conflictingCodes;

    public CnefeSplitDialog(OsmPrimitive p1, OsmPrimitive p2) {
        super(MainApplication.getMainFrame(), "CNEFE - Resolução de Conflito de Identificadores", true);
        this.obj1 = p1;
        this.obj2 = p2;

        this.codes1 = expandIbgeToNumbers(getIbgeValue(p1));
        this.codes2 = expandIbgeToNumbers(getIbgeValue(p2));
        
        this.conflictingCodes = new TreeSet<>(codes1);
        this.conflictingCodes.retainAll(codes2);

        // Pré-seleção inteligente: se um dos objetos tem APENAS os códigos em conflito (e o outro tem mais coisas),
        // o sistema seleciona o que ficaria vazio para garantir que ele mantenha o ID.
        if (codes1.equals(conflictingCodes) && !codes2.equals(conflictingCodes)) {
            this.selectedTarget = 1;
        } else if (codes2.equals(conflictingCodes) && !codes1.equals(conflictingCodes)) {
            this.selectedTarget = 2;
        }

        setSize(900, 550);
        setLocationRelativeTo(MainApplication.getMainFrame());
        initUI();
        loadData();
    }

    private String getPrimitiveTypeName(OsmPrimitive p) {
        if (p instanceof Node) return "Node";
        if (p instanceof Way) return "Way";
        if (p instanceof Relation) return "Relation";
        return "Objeto";
    }

    private void initUI() {
        setLayout(new BorderLayout());

        JPanel topPanel = new JPanel();
        topPanel.setLayout(new BoxLayout(topPanel, BoxLayout.Y_AXIS));
        topPanel.setBorder(BorderFactory.createEmptyBorder(15, 15, 10, 15));

        String conflictIdStr = compactNumbersToIbgeString(conflictingCodes);
        if (conflictIdStr == null || conflictIdStr.isEmpty()) {
            conflictIdStr = "nenhum conflito direto";
        }

        JLabel lblQuestion = new JLabel(String.format("Em qual objeto o identificador único de endereço [%s] deve permanecer?", conflictIdStr));
        lblQuestion.setFont(lblQuestion.getFont().deriveFont(Font.BOLD, 13f));
        lblQuestion.setAlignmentX(Component.LEFT_ALIGNMENT);
        topPanel.add(lblQuestion);
        topPanel.add(Box.createRigidArea(new Dimension(0, 8)));

        JLabel lblSub = new JLabel("O identificador em comum será mantido no objeto escolhido e removido do outro. Os demais códigos exclusivos de cada objeto serão preservados.");
        lblSub.setFont(lblSub.getFont().deriveFont(Font.ITALIC, 12f));
        lblSub.setAlignmentX(Component.LEFT_ALIGNMENT);
        topPanel.add(lblSub);

        add(topPanel, BorderLayout.NORTH);

        String type1 = getPrimitiveTypeName(obj1);
        String type2 = getPrimitiveTypeName(obj2);

        String col1Title = String.format("<html><center><b>%s #%d</b></center></html>", type1, obj1.getId());
        String col2Title = String.format("<html><center><b>%s #%d</b></center></html>", type2, obj2.getId());
        
        String[] columns = {"Tag / Propriedade", col1Title, col2Title};
        tableModel = new DefaultTableModel(columns, 0) {
            @Override
            public boolean isCellEditable(int row, int column) {
                return false; 
            }
        };

        comparisonTable = new JTable(tableModel);
        comparisonTable.setRowHeight(28);

        // Renderizador personalizado para destacar a coluna selecionada com fundo verde claro
        comparisonTable.setDefaultRenderer(Object.class, new DefaultTableCellRenderer() {
            @Override
            public Component getTableCellRendererComponent(JTable table, Object value, boolean isSelected, boolean hasFocus, int row, int column) {
                Component c = super.getTableCellRendererComponent(table, value, isSelected, hasFocus, row, column);
                
                if (!isSelected) {
                    if (column == 1 && selectedTarget == 1) {
                        c.setBackground(new Color(235, 247, 235)); // Verde claro para Coluna 1
                    } else if (column == 2 && selectedTarget == 2) {
                        c.setBackground(new Color(235, 247, 235)); // Verde claro para Coluna 2
                    } else {
                        c.setBackground(table.getBackground());
                    }
                }
                return c;
            }
        });

        JScrollPane scrollPane = new JScrollPane(comparisonTable);

        JPanel selectionActionBar = new JPanel(new GridLayout(1, 2, 10, 0));
        selectionActionBar.setBorder(BorderFactory.createEmptyBorder(5, 15, 5, 15));

        btnChooseObj1 = new JButton(String.format("Manter ID no %s #%d", type1, obj1.getId()));
        btnChooseObj2 = new JButton(String.format("Manter ID no %s #%d", type2, obj2.getId()));

        styleSelectionButtons();

        btnChooseObj1.addActionListener(e -> {
            selectedTarget = 1;
            styleSelectionButtons();
            comparisonTable.repaint();
        });

        btnChooseObj2.addActionListener(e -> {
            selectedTarget = 2;
            styleSelectionButtons();
            comparisonTable.repaint();
        });

        selectionActionBar.add(btnChooseObj1);
        selectionActionBar.add(btnChooseObj2);

        JPanel centerContainer = new JPanel(new BorderLayout());
        centerContainer.setBorder(BorderFactory.createTitledBorder(" Comparação Detalhada e Escolha de Destino "));
        centerContainer.add(selectionActionBar, BorderLayout.NORTH);
        centerContainer.add(scrollPane, BorderLayout.CENTER);

        add(centerContainer, BorderLayout.CENTER);

        JPanel buttonPanel = new JPanel(new FlowLayout(FlowLayout.RIGHT));
        JButton applyButton = new JButton("Aplicar Alterações");
        JButton cancelButton = new JButton("Cancelar / Não sei");

        applyButton.setBackground(new Color(60, 140, 60));
        applyButton.setForeground(Color.WHITE);

        applyButton.addActionListener(e -> executeAssignment());
        cancelButton.addActionListener(e -> dispose());

        buttonPanel.add(applyButton);
        buttonPanel.add(cancelButton);
        add(buttonPanel, BorderLayout.SOUTH);
    }

    private void styleSelectionButtons() {
        String type1 = getPrimitiveTypeName(obj1);
        String type2 = getPrimitiveTypeName(obj2);

        if (selectedTarget == 1) {
            btnChooseObj1.setText(String.format("▶ [ SELECIONADO ] Manter ID no %s #%d", type1, obj1.getId()));
            btnChooseObj1.setFont(btnChooseObj1.getFont().deriveFont(Font.BOLD));
            btnChooseObj1.setBackground(new Color(220, 240, 220));
            
            btnChooseObj2.setText(String.format("Manter ID no %s #%d", type2, obj2.getId()));
            btnChooseObj2.setFont(btnChooseObj2.getFont().deriveFont(Font.PLAIN));
            btnChooseObj2.setBackground(null);
        } else {
            btnChooseObj1.setText(String.format("Manter ID no %s #%d", type1, obj1.getId()));
            btnChooseObj1.setFont(btnChooseObj1.getFont().deriveFont(Font.PLAIN));
            btnChooseObj1.setBackground(null);
            
            btnChooseObj2.setText(String.format("▶ [ SELECIONADO ] Manter ID no %s #%d", type2, obj2.getId()));
            btnChooseObj2.setFont(btnChooseObj2.getFont().deriveFont(Font.BOLD));
            btnChooseObj2.setBackground(new Color(220, 240, 220));
        }
    }

    private String getIbgeValue(OsmPrimitive p) {
        String v = p.get("IBGE:COD_UNICO_ENDERECO");
        if (v == null || v.trim().isEmpty()) v = p.get("IBGE:CODIGO_UNICO_ENDERECO");
        return v != null ? v : "";
    }

    private void loadData() {
        tableModel.setRowCount(0);
        Set<String> allKeys = new TreeSet<>();
        allKeys.addAll(obj1.keySet());
        allKeys.addAll(obj2.keySet());

        for (String key : allKeys) {
            String v1 = obj1.get(key);
            String v2 = obj2.get(key);
            tableModel.addRow(new Object[]{
                key,
                v1 != null ? v1 : "", 
                v2 != null ? v2 : ""  
            });
        }
    }

    private void executeAssignment() {
        String key = obj1.hasKey("IBGE:COD_UNICO_ENDERECO") ? "IBGE:COD_UNICO_ENDERECO" : "IBGE:CODIGO_UNICO_ENDERECO";
        if (!obj2.hasKey(key) && obj1.hasKey(key)) key = "IBGE:COD_UNICO_ENDERECO";

        Set<Long> finalCodes1 = new TreeSet<>(codes1);
        Set<Long> finalCodes2 = new TreeSet<>(codes2);

        if (selectedTarget == 1) {
            finalCodes1.addAll(conflictingCodes);
            finalCodes2.removeAll(conflictingCodes);
        } else {
            finalCodes2.addAll(conflictingCodes);
            finalCodes1.removeAll(conflictingCodes);
        }

        String str1 = compactNumbersToIbgeString(finalCodes1);
        String str2 = compactNumbersToIbgeString(finalCodes2);

        List<Command> cmds = new ArrayList<>();
        cmds.add(new ChangePropertyCommand(obj1, key, str1 != null && !str1.isEmpty() ? str1 : null));
        cmds.add(new ChangePropertyCommand(obj2, key, str2 != null && !str2.isEmpty() ? str2 : null));

        SequenceCommand seqCmd = new SequenceCommand(
            String.format("CNEFE: Resolver conflito do ID IBGE entre %s #%d e %s #%d", getPrimitiveTypeName(obj1), obj1.getId(), getPrimitiveTypeName(obj2), obj2.getId()),
            cmds
        );

        UndoRedoHandler.getInstance().add(seqCmd);
        dispose();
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

    private String compactNumbersToIbgeString(Set<Long> numbers) {
        if (numbers == null || numbers.isEmpty()) return null;
        List<Long> list = new ArrayList<>(numbers);
        Collections.sort(list);

        List<String> chunks = new ArrayList<>();
        long rangeStart = list.get(0);
        long rangeEnd = rangeStart;

        for (int i = 1; i < list.size(); i++) {
            long current = list.get(i);
            if (current == rangeEnd + 1) {
                rangeEnd = current;
            } else {
                chunks.add(formatChunk(rangeStart, rangeEnd));
                rangeStart = current;
                rangeEnd = current;
            }
        }
        chunks.add(formatChunk(rangeStart, rangeEnd));
        return String.join(";", chunks);
    }

    private String formatChunk(long start, long end) {
        if (start == end) return String.valueOf(start);
        if (end == start + 1) return start + ";" + end;
        return start + "-" + end;
    }
}
