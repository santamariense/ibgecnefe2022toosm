package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.AutoScaleAction;
import org.openstreetmap.josm.command.ChangePropertyCommand;
import org.openstreetmap.josm.command.Command;
import org.openstreetmap.josm.command.SequenceCommand;
import org.openstreetmap.josm.data.UndoRedoHandler;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.tools.Logging;

import javax.swing.BorderFactory;
import javax.swing.Box;
import javax.swing.BoxLayout;
import javax.swing.JButton;
import javax.swing.JComponent;
import javax.swing.JDialog;
import javax.swing.JLabel;
import javax.swing.JOptionPane;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.JTextField;
import javax.swing.SwingUtilities;
import javax.swing.TransferHandler;
import javax.swing.event.DocumentEvent;
import javax.swing.event.DocumentListener;
import java.awt.BorderLayout;
import java.awt.Color;
import java.awt.Component;
import java.awt.Cursor;
import java.awt.Dimension;
import java.awt.FlowLayout;
import java.awt.Font;
import java.awt.Insets;
import java.awt.Point;
import java.awt.Toolkit;
import java.awt.datatransfer.DataFlavor;
import java.awt.datatransfer.StringSelection;
import java.awt.datatransfer.Transferable;
import java.awt.event.FocusAdapter;
import java.awt.event.FocusEvent;
import java.awt.event.MouseAdapter;
import java.awt.event.MouseEvent;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.regex.Pattern;

public class CnefeNameOrganizerDialog extends JDialog {

    private static final List<String> NAME_TAGS = CnefeNameOrganizerAction.NAME_TAGS;

    private static final String CARD_DRAG_PREFIX = "CNEFE_NAME_CARD\u0000";
    private static final String DRAG_SEP = "\u0000";

    private static final Pattern STREET_PREFIX_PATTERN = Pattern.compile(
        "^(rua|r\\.?|avenida|av\\.?|travessa|tv\\.?|alameda|al\\.?|rodovia|rod\\.?|" +
        "estrada|est\\.?|pra[cç]a|p[cç]\\.?|largo|lg\\.?|beco|viela|servid[aã]o|via|" +
        "rampa|passagem)\\b.*",
        Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE
    );

    private static final Color DUP_BG = new Color(255, 243, 205);
    private static final Color DUP_BORDER = new Color(230, 161, 0);

    private static final Color STREET_BG = new Color(227, 242, 253);
    private static final Color STREET_BORDER = new Color(21, 101, 192);

    private static final Color NAME_EMPTY_BG = new Color(255, 235, 238);
    private static final Color NAME_EMPTY_BORDER = new Color(211, 47, 47);

    private static final Color NORMAL_BG = Color.WHITE;
    private static final Color NORMAL_BORDER = new Color(155, 178, 205);

    private final List<OsmPrimitive> primitives;
    private OsmPrimitive referencePrimitive;
    private final CnefeNameOrganizerAction.ScopeType scope;
    private final Map<String, List<String>> tagValues = new LinkedHashMap<>();
    private final Map<String, JPanel> sectionPanels = new LinkedHashMap<>();
    private final Map<String, JLabel> sectionStatusLabels = new LinkedHashMap<>();
    private final Map<String, JPanel> sectionCardContainers = new LinkedHashMap<>();
    private final Map<String, JTextField> sectionAddFields = new LinkedHashMap<>();

    private JLabel lblHeaderInfo;
    private JTextField activeManualNameField;
    private JLabel lblDuplicateSummary;
    private JButton btnApply;

    public CnefeNameOrganizerDialog(List<OsmPrimitive> primitives, CnefeNameOrganizerAction.ScopeType scope) {
        super(
            MainApplication.getMainFrame(),
            "CNEFE 2022 - Organizador de Nomes",
            false
        );
        this.primitives = new ArrayList<>(primitives);
        this.referencePrimitive = this.primitives.get(0);
        this.scope = scope;

        loadInitialValuesFromPrimitive();

        setSize(680, 620);
        setMinimumSize(new Dimension(500, 440));
        setLocationRelativeTo(MainApplication.getMainFrame());
        initUI();
        rebuildAllSections();
    }

    private void loadInitialValuesFromPrimitive() {
        tagValues.clear();
        for (String tag : NAME_TAGS) {
            List<String> parsed = splitSemicolonValuesKeepDuplicates(referencePrimitive.get(tag));
            if ("name".equals(tag) && parsed.size() > 1) {
                String primary = parsed.get(0);
                List<String> extra = new ArrayList<>(parsed.subList(1, parsed.size()));
                tagValues.put("name", new ArrayList<>(Collections.singletonList(primary)));
                List<String> altList = tagValues.computeIfAbsent("alt_name", k -> new ArrayList<>());
                altList.addAll(extra);
            } else {
                tagValues.put(tag, parsed);
            }
        }
    }

    private void refreshHeaderInfoText() {
        if (lblHeaderInfo == null) return;
        String scopeLabel = (scope == CnefeNameOrganizerAction.ScopeType.STREETS_HIGHWAY)
            ? "Ruas (type:way highway=*)"
            : "Lugares (place=*)";

        String titleInfo;
        if (primitives.size() == 1) {
            String objName = referencePrimitive.get("name");
            titleInfo = String.format(
                "%s — %s #%d%s",
                scopeLabel,
                referencePrimitive.getType().getAPIName(),
                referencePrimitive.getId(),
                (objName != null && !objName.isBlank()) ? " — \"" + objName + "\"" : ""
            );
        } else {
            String objName = referencePrimitive.get("name");
            titleInfo = String.format(
                "%s — %d objetos selecionados%s",
                scopeLabel,
                primitives.size(),
                (objName != null && !objName.isBlank()) ? " — \"" + objName + "\"" : ""
            );
        }
        lblHeaderInfo.setText(titleInfo);
    }

    private static List<String> splitSemicolonValuesKeepDuplicates(String raw) {
        List<String> result = new ArrayList<>();
        if (raw == null || raw.trim().isEmpty()) {
            return result;
        }
        for (String part : raw.split(";")) {
            String trimmed = part.trim();
            if (!trimmed.isEmpty()) {
                result.add(trimmed);
            }
        }
        return result;
    }

    private static String joinSemicolonValues(List<String> values) {
        if (values == null || values.isEmpty()) {
            return null;
        }
        List<String> cleaned = new ArrayList<>();
        for (String v : values) {
            if (v != null && !v.trim().isEmpty()) {
                String t = v.trim();
                if (!cleaned.contains(t)) {
                    cleaned.add(t);
                }
            }
        }
        if (cleaned.isEmpty()) {
            return null;
        }
        return String.join(";", cleaned);
    }

    private static String normalizeForDuplicateCheck(String val) {
        if (val == null) return "";
        return val.replaceAll("\\s+", " ").trim().toLowerCase(Locale.ROOT);
    }

    private static boolean isStreetName(String val) {
        if (val == null) return false;
        String trimmed = val.replaceAll("\\s+", " ").trim();
        if (trimmed.isEmpty()) return false;
        return STREET_PREFIX_PATTERN.matcher(trimmed).matches();
    }

    private String getEffectivePrimaryName() {
        List<String> names = tagValues.get("name");
        if (names != null && !names.isEmpty() && names.get(0) != null && !names.get(0).trim().isEmpty()) {
            return names.get(0).trim();
        }
        if (activeManualNameField != null) {
            String draft = activeManualNameField.getText().trim();
            if (!draft.isEmpty()) {
                return draft;
            }
        }
        return "";
    }

    private boolean isNameTagEmpty() {
        return getEffectivePrimaryName().isEmpty();
    }

    private void syncDraftNameState() {
        boolean nameEmpty = isNameTagEmpty();
        if (btnApply != null) {
            btnApply.setEnabled(!nameEmpty);
            btnApply.setToolTipText(
                nameEmpty ? "Preencha a tag 'name' para habilitar Aplicar" : "Aplicar alterações"
            );
        }

        JPanel nameSection = sectionPanels.get("name");
        JLabel nameStatus = sectionStatusLabels.get("name");
        if (nameSection != null) {
            if (nameEmpty) {
                nameSection.setBackground(NAME_EMPTY_BG);
                nameSection.setBorder(BorderFactory.createCompoundBorder(
                    BorderFactory.createLineBorder(NAME_EMPTY_BORDER, 2),
                    BorderFactory.createEmptyBorder(4, 6, 4, 6)
                ));
            } else {
                nameSection.setBackground(new Color(244, 249, 255));
                nameSection.setBorder(BorderFactory.createCompoundBorder(
                    BorderFactory.createLineBorder(new Color(33, 150, 243), 2),
                    BorderFactory.createEmptyBorder(4, 6, 4, 6)
                ));
            }
        }

        if (nameStatus != null) {
            if (nameEmpty) {
                nameStatus.setText("(vazio — obrigatório)");
                nameStatus.setForeground(NAME_EMPTY_BORDER);
                nameStatus.setFont(nameStatus.getFont().deriveFont(Font.BOLD, 10.5f));
            } else {
                nameStatus.setText("(obrigatório, máx. 1)");
                nameStatus.setForeground(new Color(100, 100, 100));
                nameStatus.setFont(nameStatus.getFont().deriveFont(Font.ITALIC, 10.5f));
            }
        }

        updateSummaryBanner();
    }

    private void updateSummaryBanner() {
        if (lblDuplicateSummary == null) return;
        boolean nameEmpty = isNameTagEmpty();
        Set<String> duplicates = findDuplicateNormalizedValues();

        List<String> alerts = new ArrayList<>();
        if (nameEmpty) {
            alerts.add("⚠ 'name' está vazio (Aplicar desativado)");
        }
        if (!duplicates.isEmpty()) {
            alerts.add("⚠ " + duplicates.size() + " nome(s) duplicado(s)");
        }
        lblDuplicateSummary.setText(alerts.isEmpty() ? " " : String.join("  |  ", alerts));
    }

    private Set<String> findDuplicateNormalizedValues() {
        Map<String, Integer> counts = new HashMap<>();
        for (String tag : NAME_TAGS) {
            List<String> vals = tagValues.getOrDefault(tag, Collections.emptyList());
            for (String v : vals) {
                String norm = normalizeForDuplicateCheck(v);
                if (!norm.isEmpty()) {
                    counts.put(norm, counts.getOrDefault(norm, 0) + 1);
                }
            }
        }
        Set<String> duplicates = new HashSet<>();
        for (Map.Entry<String, Integer> entry : counts.entrySet()) {
            if (entry.getValue() > 1) {
                duplicates.add(entry.getKey());
            }
        }
        return duplicates;
    }

    private void initUI() {
        setLayout(new BorderLayout(4, 4));

        JPanel headerPanel = new JPanel();
        headerPanel.setLayout(new BoxLayout(headerPanel, BoxLayout.Y_AXIS));
        headerPanel.setBorder(BorderFactory.createEmptyBorder(6, 10, 2, 10));

        lblHeaderInfo = new JLabel(" ");
        lblHeaderInfo.setFont(lblHeaderInfo.getFont().deriveFont(Font.BOLD, 12.5f));
        lblHeaderInfo.setAlignmentX(Component.LEFT_ALIGNMENT);
        refreshHeaderInfoText();

        JLabel lblHint = new JLabel(
            "Edite direto no card ou arraste pela alça (⠿) para outra tag. \"name\" é obrigatório e aceita 1 valor."
        );
        lblHint.setFont(lblHint.getFont().deriveFont(Font.PLAIN, 11f));
        lblHint.setForeground(new Color(85, 85, 85));
        lblHint.setAlignmentX(Component.LEFT_ALIGNMENT);

        lblDuplicateSummary = new JLabel(" ");
        lblDuplicateSummary.setFont(lblDuplicateSummary.getFont().deriveFont(Font.BOLD, 11f));
        lblDuplicateSummary.setForeground(new Color(175, 105, 0));
        lblDuplicateSummary.setAlignmentX(Component.LEFT_ALIGNMENT);

        headerPanel.add(lblHeaderInfo);
        headerPanel.add(lblHint);
        headerPanel.add(lblDuplicateSummary);
        add(headerPanel, BorderLayout.NORTH);

        JPanel verticalSectionsPanel = new JPanel();
        verticalSectionsPanel.setLayout(new BoxLayout(verticalSectionsPanel, BoxLayout.Y_AXIS));
        verticalSectionsPanel.setBorder(BorderFactory.createEmptyBorder(2, 8, 4, 8));

        for (int i = 0; i < NAME_TAGS.size(); i++) {
            String tag = NAME_TAGS.get(i);
            JPanel section = buildTagSection(tag);
            section.setAlignmentX(Component.LEFT_ALIGNMENT);
            verticalSectionsPanel.add(section);
            if (i < NAME_TAGS.size() - 1) {
                verticalSectionsPanel.add(Box.createRigidArea(new Dimension(0, 5)));
            }
        }

        JScrollPane mainScroll = new JScrollPane(verticalSectionsPanel);
        mainScroll.setBorder(BorderFactory.createEmptyBorder());
        mainScroll.getVerticalScrollBar().setUnitIncrement(16);
        add(mainScroll, BorderLayout.CENTER);

        JPanel footerPanel = new JPanel(new FlowLayout(FlowLayout.RIGHT, 6, 4));
        JButton btnReset = new JButton("Restaurar");
        JButton btnCancel = new JButton("Cancelar");
        btnApply = new JButton("Aplicar");

        btnApply.setBackground(new Color(46, 125, 50));
        btnApply.setForeground(Color.WHITE);
        btnApply.setFont(btnApply.getFont().deriveFont(Font.BOLD, 11.5f));

        btnReset.addActionListener(e -> {
            loadInitialValuesFromPrimitive();
            rebuildAllSections();
        });
        btnCancel.addActionListener(e -> dispose());
        btnApply.addActionListener(e -> applyChangesToPrimitives());

        footerPanel.add(btnReset);
        footerPanel.add(btnCancel);
        footerPanel.add(btnApply);
        add(footerPanel, BorderLayout.SOUTH);
    }

    private JPanel buildTagSection(String tag) {
        boolean isPrimaryName = "name".equals(tag);
        SectionDropTransferHandler sectionDropHandler = new SectionDropTransferHandler(tag);

        JPanel sectionPanel = new JPanel(new BorderLayout(4, 3));
        sectionPanel.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(isPrimaryName ? new Color(33, 150, 243) : new Color(195, 195, 195), isPrimaryName ? 2 : 1),
            BorderFactory.createEmptyBorder(4, 6, 4, 6)
        ));
        sectionPanel.setBackground(isPrimaryName ? new Color(244, 249, 255) : new Color(250, 250, 250));
        sectionPanel.setTransferHandler(sectionDropHandler);
        sectionPanels.put(tag, sectionPanel);

        JPanel topRow = new JPanel(new BorderLayout(4, 0));
        topRow.setOpaque(false);
        topRow.setTransferHandler(sectionDropHandler);

        JPanel titleLeft = new JPanel(new FlowLayout(FlowLayout.LEFT, 4, 0));
        titleLeft.setOpaque(false);

        JLabel lblTag = new JLabel(tag);
        lblTag.setFont(lblTag.getFont().deriveFont(Font.BOLD, 12f));

        JLabel lblRule = new JLabel(isPrimaryName ? "(obrigatório, máx. 1)" : "(múltiplos)");
        lblRule.setFont(lblRule.getFont().deriveFont(Font.ITALIC, 10.5f));
        lblRule.setForeground(new Color(100, 100, 100));
        sectionStatusLabels.put(tag, lblRule);

        titleLeft.add(lblTag);
        titleLeft.add(lblRule);
        topRow.add(titleLeft, BorderLayout.WEST);

        if (isPrimaryName) {
            JPanel nameActions = new JPanel(new FlowLayout(FlowLayout.RIGHT, 4, 0));
            nameActions.setOpaque(false);

            JButton btnSelectAllWithName = new JButton("Selecionar trechos + zoom");
            btnSelectAllWithName.setFont(btnSelectAllWithName.getFont().deriveFont(11f));
            btnSelectAllWithName.setMargin(new Insets(1, 6, 1, 6));
            btnSelectAllWithName.setToolTipText(
                "Seleciona apenas os objetos do mesmo tipo com todas as tags de nome idênticas e aproxima o zoom"
            );
            btnSelectAllWithName.addActionListener(e -> selectAllSegmentsWithIdenticalNameTagsAndZoom());

            JButton btnCopyWeb = new JButton("Copiar nome para a ferramenta web");
            btnCopyWeb.setFont(btnCopyWeb.getFont().deriveFont(11f));
            btnCopyWeb.setMargin(new Insets(1, 6, 1, 6));
            btnCopyWeb.setToolTipText("Copia o valor atual de 'name' para a área de transferência");
            btnCopyWeb.addActionListener(e -> copyNameToClipboard());

            nameActions.add(btnSelectAllWithName);
            nameActions.add(btnCopyWeb);
            topRow.add(nameActions, BorderLayout.EAST);
        }

        sectionPanel.add(topRow, BorderLayout.NORTH);

        JPanel cardsContainer = new JPanel();
        cardsContainer.setLayout(new BoxLayout(cardsContainer, BoxLayout.Y_AXIS));
        cardsContainer.setOpaque(false);
        cardsContainer.setTransferHandler(sectionDropHandler);

        sectionCardContainers.put(tag, cardsContainer);
        sectionPanel.add(cardsContainer, BorderLayout.CENTER);

        if (!isPrimaryName) {
            JPanel addRow = new JPanel(new BorderLayout(4, 0));
            addRow.setOpaque(false);

            JTextField txtNew = new JTextField();
            txtNew.setFont(txtNew.getFont().deriveFont(11.5f));
            txtNew.setToolTipText("Novo valor para " + tag + " (Enter ou +)");
            txtNew.setTransferHandler(new RejectCardDropTextFieldTransferHandler(txtNew.getTransferHandler()));
            txtNew.addActionListener(e -> addValueFromField(tag));

            JButton btnAdd = new JButton("+");
            btnAdd.setFont(btnAdd.getFont().deriveFont(Font.BOLD, 11.5f));
            btnAdd.setMargin(new Insets(1, 7, 1, 7));
            btnAdd.setToolTipText("Adicionar valor em " + tag);
            btnAdd.addActionListener(e -> addValueFromField(tag));

            sectionAddFields.put(tag, txtNew);
            addRow.add(txtNew, BorderLayout.CENTER);
            addRow.add(btnAdd, BorderLayout.EAST);

            sectionPanel.add(addRow, BorderLayout.SOUTH);
        }

        return sectionPanel;
    }

    private void selectAllSegmentsWithIdenticalNameTagsAndZoom() {
        String targetName = getEffectivePrimaryName();
        if (targetName.isEmpty()) {
            JOptionPane.showMessageDialog(
                this,
                "A tag 'name' está vazia no momento.",
                "Nada para selecionar",
                JOptionPane.INFORMATION_MESSAGE
            );
            return;
        }

        Map<String, String> expectedByTag = new LinkedHashMap<>();
        for (String tag : NAME_TAGS) {
            if ("name".equals(tag)) {
                expectedByTag.put("name", targetName);
            } else {
                expectedByTag.put(tag, joinSemicolonValues(tagValues.get(tag)));
            }
        }

        DataSet ds = (MainApplication.getLayerManager() != null)
            ? MainApplication.getLayerManager().getActiveDataSet()
            : null;

        if (ds == null) {
            JOptionPane.showMessageDialog(
                this,
                "Nenhuma camada de dados OSM ativa encontrada.",
                "CNEFE 2022 - Organizador de Nomes",
                JOptionPane.WARNING_MESSAGE
            );
            return;
        }

        String normalizedTargetName = CnefeNameOrganizerAction.normalizeTagForComparison(targetName);
        List<OsmPrimitive> matches = new ArrayList<>();
        List<OsmPrimitive> excludedSameNameDifferentOtherTags = new ArrayList<>();

        for (OsmPrimitive p : ds.allPrimitives()) {
            if (p != null && !p.isDeleted() && CnefeNameOrganizerAction.matchesSelectionScope(p, scope)) {
                if (CnefeNameOrganizerAction.hasIdenticalAllNameTags(p, expectedByTag)) {
                    matches.add(p);
                } else {
                    String pName = CnefeNameOrganizerAction.normalizeTagForComparison(p.get("name"));
                    if (Objects.equals(pName, normalizedTargetName)) {
                        excludedSameNameDifferentOtherTags.add(p);
                    }
                }
            }
        }

        if (matches.isEmpty()) {
            String extraMsg = excludedSameNameDifferentOtherTags.isEmpty()
                ? ""
                : "\n\nAtenção: há " + excludedSameNameDifferentOtherTags.size()
                    + " objeto(s) do mesmo tipo com name=\"" + targetName
                    + "\" que ficaram de fora por terem outras tags de nome diferentes — ajuste manualmente.";
            JOptionPane.showMessageDialog(
                this,
                "Nenhum objeto do mesmo tipo possui todas as tags de nome idênticas." + extraMsg,
                "CNEFE 2022 - Organizador de Nomes",
                JOptionPane.INFORMATION_MESSAGE
            );
            return;
        }

        ds.setSelected(matches);
        this.primitives.clear();
        this.primitives.addAll(matches);
        this.referencePrimitive = matches.get(0);
        refreshHeaderInfoText();

        StringBuilder msg = new StringBuilder();
        msg.append("<b>CNEFE 2022 — Conferência visual</b><br>")
           .append("Selecionados <b>").append(matches.size())
           .append("</b> objeto(s) do mesmo tipo com todas as tags de nome idênticas (<b>name=\"")
           .append(escapeHtml(targetName)).append("\"</b>).<br>")
           .append("Confira visualmente no mapa se todas as geometrias pertencem ao <b>mesmo objeto</b>.");

        if (!excludedSameNameDifferentOtherTags.isEmpty()) {
            msg.append("<br><span style='color:#b26a00;'><b>Atenção:</b> ")
               .append(excludedSameNameDifferentOtherTags.size())
               .append(" geometria(s) com <b>name=\"").append(escapeHtml(targetName))
               .append("\"</b> ficaram de fora por terem outras variações de nomes distintas — ajuste manualmente.</span>");
        }

        SwingUtilities.invokeLater(() -> {
            try {
                if (MainApplication.getMap() != null && MainApplication.getMap().mapView != null) {
                    AutoScaleAction.zoomToSelection();
                }
            } catch (Throwable t) {
                Logging.warn("CNEFE 2022: falha ao aproximar para a seleção: " + t.getMessage());
            }

            try {
                Notification n = new Notification(msg.toString()).setDuration(9000);
                n.show();
            } catch (Throwable ignored) {
            }
        });
    }

    private void addValueFromField(String tag) {
        if ("name".equals(tag)) return;
        JTextField field = sectionAddFields.get(tag);
        if (field == null) return;
        String val = field.getText().trim();
        if (val.isEmpty()) return;

        assignValueToTag(tag, val, null, -1);
        field.setText("");
        rebuildAllSections();
    }

    private void confirmManualPrimaryName() {
        if (activeManualNameField == null) return;
        String typed = activeManualNameField.getText().trim();
        if (!typed.isEmpty()) {
            activeManualNameField = null;
            assignValueToTag("name", typed, null, -1);
            rebuildAllSections();
        }
    }

    private void assignValueToTag(String targetTag, String value, String sourceTag, int sourceIndex) {
        String cleanVal = value != null ? value.trim() : "";
        if (cleanVal.isEmpty()) return;

        if ("name".equals(targetTag)) {
            List<String> currentNameList = tagValues.computeIfAbsent("name", k -> new ArrayList<>());
            if (!currentNameList.isEmpty() && currentNameList.get(0) != null && !currentNameList.get(0).trim().isEmpty()) {
                return;
            }

            if (sourceTag != null && sourceIndex >= 0) {
                List<String> srcList = tagValues.get(sourceTag);
                if (srcList != null && sourceIndex < srcList.size()) {
                    srcList.remove(sourceIndex);
                }
            }

            currentNameList.clear();
            currentNameList.add(cleanVal);
            return;
        }

        if (sourceTag != null && sourceIndex >= 0) {
            if (sourceTag.equals(targetTag)) {
                return;
            }
            List<String> srcList = tagValues.get(sourceTag);
            if (srcList != null && sourceIndex < srcList.size()) {
                srcList.remove(sourceIndex);
            }
        }

        List<String> targetList = tagValues.computeIfAbsent(targetTag, k -> new ArrayList<>());
        targetList.add(cleanVal);
    }

    private void rebuildAllSections() {
        activeManualNameField = null;
        boolean nameEmpty = isNameTagEmpty();
        if (btnApply != null) {
            btnApply.setEnabled(!nameEmpty);
            btnApply.setToolTipText(
                nameEmpty ? "Preencha a tag 'name' para habilitar Aplicar" : "Aplicar alterações"
            );
        }

        Set<String> duplicates = findDuplicateNormalizedValues();
        updateSummaryBanner();

        for (String tag : NAME_TAGS) {
            boolean isPrimaryName = "name".equals(tag);
            JPanel sectionPanel = sectionPanels.get(tag);
            JLabel statusLbl = sectionStatusLabels.get(tag);

            if (sectionPanel != null) {
                if (isPrimaryName && nameEmpty) {
                    sectionPanel.setBackground(NAME_EMPTY_BG);
                    sectionPanel.setBorder(BorderFactory.createCompoundBorder(
                        BorderFactory.createLineBorder(NAME_EMPTY_BORDER, 2),
                        BorderFactory.createEmptyBorder(4, 6, 4, 6)
                    ));
                } else if (isPrimaryName) {
                    sectionPanel.setBackground(new Color(244, 249, 255));
                    sectionPanel.setBorder(BorderFactory.createCompoundBorder(
                        BorderFactory.createLineBorder(new Color(33, 150, 243), 2),
                        BorderFactory.createEmptyBorder(4, 6, 4, 6)
                    ));
                } else {
                    sectionPanel.setBackground(new Color(250, 250, 250));
                    sectionPanel.setBorder(BorderFactory.createCompoundBorder(
                        BorderFactory.createLineBorder(new Color(195, 195, 195), 1),
                        BorderFactory.createEmptyBorder(4, 6, 4, 6)
                    ));
                }
            }

            if (statusLbl != null && isPrimaryName) {
                if (nameEmpty) {
                    statusLbl.setText("(vazio — obrigatório)");
                    statusLbl.setForeground(NAME_EMPTY_BORDER);
                    statusLbl.setFont(statusLbl.getFont().deriveFont(Font.BOLD, 10.5f));
                } else {
                    statusLbl.setText("(obrigatório, máx. 1)");
                    statusLbl.setForeground(new Color(100, 100, 100));
                    statusLbl.setFont(statusLbl.getFont().deriveFont(Font.ITALIC, 10.5f));
                }
            }

            JPanel container = sectionCardContainers.get(tag);
            if (container == null) continue;
            container.removeAll();

            List<String> values = tagValues.getOrDefault(tag, new ArrayList<>());
            if (values.isEmpty()) {
                if (isPrimaryName) {
                    JPanel emptyNameRow = new JPanel(new BorderLayout(4, 0));
                    emptyNameRow.setOpaque(false);
                    emptyNameRow.setMaximumSize(new Dimension(Integer.MAX_VALUE, 28));
                    emptyNameRow.setAlignmentX(Component.LEFT_ALIGNMENT);
                    emptyNameRow.setTransferHandler(new SectionDropTransferHandler("name"));

                    JLabel dropHint = new JLabel("Arraste 1 card ou digite:");
                    dropHint.setFont(dropHint.getFont().deriveFont(Font.BOLD, 10.5f));
                    dropHint.setForeground(NAME_EMPTY_BORDER);
                    dropHint.setTransferHandler(new SectionDropTransferHandler("name"));

                    JTextField manualNameField = new JTextField();
                    manualNameField.setFont(manualNameField.getFont().deriveFont(11.5f));
                    manualNameField.setToolTipText("Digite o nome para name e clique em + ou pressione Enter");
                    manualNameField.setTransferHandler(
                        new RejectCardDropTextFieldTransferHandler(manualNameField.getTransferHandler())
                    );
                    activeManualNameField = manualNameField;

                    JButton btnAddName = new JButton("+");
                    btnAddName.setFont(btnAddName.getFont().deriveFont(Font.BOLD, 11.5f));
                    btnAddName.setMargin(new Insets(1, 7, 1, 7));
                    btnAddName.setToolTipText("Confirmar valor em name (máx. 1)");
                    btnAddName.addActionListener(e -> confirmManualPrimaryName());

                    manualNameField.getDocument().addDocumentListener(new DocumentListener() {
                        @Override
                        public void insertUpdate(DocumentEvent e) {
                            syncDraftNameState();
                        }

                        @Override
                        public void removeUpdate(DocumentEvent e) {
                            syncDraftNameState();
                        }

                        @Override
                        public void changedUpdate(DocumentEvent e) {
                            syncDraftNameState();
                        }
                    });

                    manualNameField.addActionListener(e -> confirmManualPrimaryName());
                    manualNameField.addFocusListener(new FocusAdapter() {
                        @Override
                        public void focusLost(FocusEvent e) {
                            if (e.getOppositeComponent() == btnAddName) {
                                return;
                            }
                            String typed = manualNameField.getText().trim();
                            if (!typed.isEmpty()) {
                                confirmManualPrimaryName();
                            }
                        }
                    });

                    emptyNameRow.add(dropHint, BorderLayout.WEST);
                    emptyNameRow.add(manualNameField, BorderLayout.CENTER);
                    emptyNameRow.add(btnAddName, BorderLayout.EAST);
                    container.add(emptyNameRow);
                } else {
                    JLabel emptyHint = new JLabel("Vazio");
                    emptyHint.setFont(emptyHint.getFont().deriveFont(Font.ITALIC, 10.5f));
                    emptyHint.setForeground(new Color(145, 145, 145));
                    emptyHint.setBorder(BorderFactory.createEmptyBorder(1, 2, 1, 2));
                    emptyHint.setAlignmentX(Component.LEFT_ALIGNMENT);
                    emptyHint.setTransferHandler(new SectionDropTransferHandler(tag));
                    container.add(emptyHint);
                }
            } else {
                for (int i = 0; i < values.size(); i++) {
                    String val = values.get(i);
                    boolean isDuplicate = duplicates.contains(normalizeForDuplicateCheck(val));
                    boolean isStreet = isStreetName(val);
                    container.add(createInlineEditableCard(tag, i, val, isDuplicate, isStreet));
                    if (i < values.size() - 1) {
                        container.add(Box.createRigidArea(new Dimension(0, 3)));
                    }
                }
            }

            container.revalidate();
            container.repaint();
        }
    }

    private JPanel createInlineEditableCard(
            String tag,
            int index,
            String textValue,
            boolean isDuplicate,
            boolean isStreet) {
        SectionDropTransferHandler sectionDropHandler = new SectionDropTransferHandler(tag);

        Color bg = isDuplicate ? DUP_BG : (isStreet ? STREET_BG : NORMAL_BG);
        Color borderColor = isDuplicate ? DUP_BORDER : (isStreet ? STREET_BORDER : NORMAL_BORDER);
        int borderThickness = (isDuplicate || isStreet) ? 2 : 1;

        JPanel card = new JPanel(new BorderLayout(4, 0));
        card.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(borderColor, borderThickness),
            BorderFactory.createEmptyBorder(2, 5, 2, 4)
        ));
        card.setBackground(bg);
        card.setMaximumSize(new Dimension(Integer.MAX_VALUE, isStreet ? 32 : 28));
        card.setAlignmentX(Component.LEFT_ALIGNMENT);

        JLabel dragHandle = new JLabel("⠿");
        dragHandle.setFont(dragHandle.getFont().deriveFont(Font.BOLD, 13f));
        dragHandle.setForeground(new Color(95, 95, 95));
        dragHandle.setCursor(Cursor.getPredefinedCursor(Cursor.MOVE_CURSOR));
        dragHandle.setToolTipText("Arraste para mover este card para outra tag");

        JTextField inlineField = new JTextField(textValue);
        inlineField.setFont(inlineField.getFont().deriveFont(
            isStreet ? Font.BOLD : Font.PLAIN,
            isStreet ? 12.5f : 11.5f
        ));
        inlineField.setForeground(isStreet ? new Color(13, 71, 161) : new Color(33, 33, 33));
        inlineField.setBackground(bg);
        inlineField.setBorder(BorderFactory.createEmptyBorder(1, 3, 1, 3));
        inlineField.setTransferHandler(new RejectCardDropTextFieldTransferHandler(inlineField.getTransferHandler()));
        inlineField.setToolTipText(
            isDuplicate
                ? "Nome duplicado! Edite aqui ou remova."
                : (isStreet ? "Logradouro em destaque — edite aqui" : "Edite diretamente aqui")
        );

        Runnable commitInlineEdit = () -> {
            List<String> list = tagValues.get(tag);
            if (list == null || index < 0 || index >= list.size()) return;
            String updated = inlineField.getText().trim();
            if (updated.isEmpty()) {
                list.remove(index);
                SwingUtilities.invokeLater(this::rebuildAllSections);
            } else if (!updated.equals(list.get(index))) {
                list.set(index, updated);
                SwingUtilities.invokeLater(this::rebuildAllSections);
            }
        };

        inlineField.addActionListener(e -> commitInlineEdit.run());
        inlineField.addFocusListener(new FocusAdapter() {
            @Override
            public void focusLost(FocusEvent e) {
                commitInlineEdit.run();
            }
        });

        JPanel rightPanel = new JPanel(new FlowLayout(FlowLayout.RIGHT, 3, 0));
        rightPanel.setOpaque(false);

        if (isDuplicate) {
            JLabel dupBadge = new JLabel("⚠ Duplicado");
            dupBadge.setFont(dupBadge.getFont().deriveFont(Font.BOLD, 10f));
            dupBadge.setForeground(new Color(165, 95, 0));
            rightPanel.add(dupBadge);
        }

        JButton btnDelete = new JButton("×");
        btnDelete.setFont(btnDelete.getFont().deriveFont(Font.BOLD, 11f));
        btnDelete.setMargin(new Insets(0, 5, 0, 5));
        btnDelete.setForeground(new Color(180, 30, 30));
        btnDelete.setToolTipText("Remover");
        btnDelete.addActionListener(e -> {
            List<String> list = tagValues.get(tag);
            if (list != null && index >= 0 && index < list.size()) {
                list.remove(index);
                rebuildAllSections();
            }
        });
        rightPanel.add(btnDelete);

        CardDragTransferHandler dragHandler = new CardDragTransferHandler(tag, index, textValue);
        dragHandle.setTransferHandler(dragHandler);
        card.setTransferHandler(sectionDropHandler);

        MouseAdapter dragMouseAdapter = new MouseAdapter() {
            private Point pressPoint;

            @Override
            public void mousePressed(MouseEvent e) {
                pressPoint = e.getPoint();
            }

            @Override
            public void mouseDragged(MouseEvent e) {
                if (pressPoint != null && pressPoint.distance(e.getPoint()) > 3) {
                    JComponent comp = (JComponent) e.getSource();
                    TransferHandler handler = comp.getTransferHandler();
                    if (handler != null) {
                        handler.exportAsDrag(comp, e, TransferHandler.MOVE);
                        pressPoint = null;
                    }
                }
            }
        };

        dragHandle.addMouseListener(dragMouseAdapter);
        dragHandle.addMouseMotionListener(dragMouseAdapter);

        card.add(dragHandle, BorderLayout.WEST);
        card.add(inlineField, BorderLayout.CENTER);
        card.add(rightPanel, BorderLayout.EAST);

        return card;
    }

    private void copyNameToClipboard() {
        String nameToCopy = getEffectivePrimaryName();

        if (nameToCopy.isEmpty()) {
            JOptionPane.showMessageDialog(
                this,
                "A tag 'name' está vazia no momento.",
                "Nada para copiar",
                JOptionPane.INFORMATION_MESSAGE
            );
            return;
        }

        StringSelection selection = new StringSelection(nameToCopy);
        Toolkit.getDefaultToolkit().getSystemClipboard().setContents(selection, selection);

        try {
            Notification n = new Notification(
                "<b>CNEFE 2022</b><br>Nome copiado para a área de transferência: <b>" + escapeHtml(nameToCopy) + "</b>"
            ).setDuration(3000);
            n.show();
        } catch (Throwable ignored) {
        }
    }

    private static String escapeHtml(String s) {
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
    }

    private void applyChangesToPrimitives() {
        if (activeManualNameField != null) {
            String typed = activeManualNameField.getText().trim();
            if (!typed.isEmpty()) {
                activeManualNameField = null;
                assignValueToTag("name", typed, null, -1);
            }
        }

        if (isNameTagEmpty()) {
            rebuildAllSections();
            return;
        }

        List<Command> cmds = new ArrayList<>();

        for (OsmPrimitive prim : primitives) {
            for (String tag : NAME_TAGS) {
                List<String> vals = tagValues.getOrDefault(tag, new ArrayList<>());
                if ("name".equals(tag) && vals.size() > 1) {
                    vals = vals.subList(0, 1);
                }
                String newValue = joinSemicolonValues(vals);
                String oldValue = prim.get(tag);

                boolean different = (newValue == null && oldValue != null)
                    || (newValue != null && !newValue.equals(oldValue));

                if (different) {
                    cmds.add(new ChangePropertyCommand(prim, tag, newValue));
                }
            }
        }

        if (!cmds.isEmpty()) {
            String desc = primitives.size() == 1
                ? String.format("CNEFE: Organizar nomes de %s #%d", referencePrimitive.getType().getAPIName(), referencePrimitive.getId())
                : String.format("CNEFE: Organizar nomes de %d objetos", primitives.size());
            SequenceCommand seq = new SequenceCommand(desc, cmds);
            UndoRedoHandler.getInstance().add(seq);
        }

        dispose();
    }

    private static boolean isCardPayload(TransferHandler.TransferSupport support) {
        if (!support.isDataFlavorSupported(DataFlavor.stringFlavor)) {
            return false;
        }
        try {
            Object data = support.getTransferable().getTransferData(DataFlavor.stringFlavor);
            return data instanceof String && ((String) data).startsWith(CARD_DRAG_PREFIX);
        } catch (Exception e) {
            return false;
        }
    }

    private static final class RejectCardDropTextFieldTransferHandler extends TransferHandler {
        private final TransferHandler delegate;

        RejectCardDropTextFieldTransferHandler(TransferHandler delegate) {
            this.delegate = delegate;
        }

        @Override
        public boolean canImport(TransferSupport support) {
            if (isCardPayload(support)) {
                return false;
            }
            return delegate != null && delegate.canImport(support);
        }

        @Override
        public boolean importData(TransferSupport support) {
            if (isCardPayload(support)) {
                return false;
            }
            return delegate != null && delegate.importData(support);
        }
    }

    private static final class CardDragTransferHandler extends TransferHandler {
        private final String sourceTag;
        private final int sourceIndex;
        private final String value;

        CardDragTransferHandler(String sourceTag, int sourceIndex, String value) {
            this.sourceTag = sourceTag;
            this.sourceIndex = sourceIndex;
            this.value = value;
        }

        @Override
        public int getSourceActions(JComponent c) {
            return MOVE;
        }

        @Override
        protected Transferable createTransferable(JComponent c) {
            String payload = CARD_DRAG_PREFIX + sourceTag + DRAG_SEP + sourceIndex + DRAG_SEP + value;
            return new StringSelection(payload);
        }
    }

    private final class SectionDropTransferHandler extends TransferHandler {
        private final String targetTag;

        SectionDropTransferHandler(String targetTag) {
            this.targetTag = targetTag;
        }

        @Override
        public boolean canImport(TransferSupport support) {
            if (!isCardPayload(support)) {
                return false;
            }
            if ("name".equals(targetTag) && !isNameTagEmpty()) {
                return false;
            }
            return true;
        }

        @Override
        public boolean importData(TransferSupport support) {
            if (!canImport(support)) {
                return false;
            }
            try {
                String raw = (String) support.getTransferable().getTransferData(DataFlavor.stringFlavor);
                if (raw == null || !raw.startsWith(CARD_DRAG_PREFIX)) return false;

                String body = raw.substring(CARD_DRAG_PREFIX.length());
                String[] parts = body.split(DRAG_SEP, 3);
                if (parts.length == 3) {
                    String srcTag = parts[0];
                    int srcIdx = Integer.parseInt(parts[1]);
                    String val = parts[2];
                    assignValueToTag(targetTag, val, srcTag, srcIdx);
                    rebuildAllSections();
                    return true;
                }
            } catch (Exception ignored) {
            }
            return false;
        }
    }
}
