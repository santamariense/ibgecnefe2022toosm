package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.command.ChangePropertyCommand;
import org.openstreetmap.josm.command.Command;
import org.openstreetmap.josm.command.SequenceCommand;
import org.openstreetmap.josm.data.Bounds;
import org.openstreetmap.josm.data.UndoRedoHandler;
import org.openstreetmap.josm.data.coor.EastNorth;
import org.openstreetmap.josm.data.osm.DataSelectionListener;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.data.osm.event.SelectionEventManager;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.MapView;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.gui.layer.MapViewPaintable;
import org.openstreetmap.josm.tools.GBC;
import org.openstreetmap.josm.tools.Logging;

import javax.swing.BorderFactory;
import javax.swing.JButton;
import javax.swing.JCheckBox;
import javax.swing.JDialog;
import javax.swing.JLabel;
import javax.swing.JOptionPane;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.JTabbedPane;
import javax.swing.JTextField;
import javax.swing.JTextPane;
import javax.swing.SwingUtilities;
import javax.swing.UIManager;
import javax.swing.event.DocumentEvent;
import javax.swing.event.DocumentListener;
import javax.swing.text.BadLocationException;
import javax.swing.text.SimpleAttributeSet;
import javax.swing.text.StyleConstants;
import javax.swing.text.StyledDocument;
import java.awt.AlphaComposite;
import java.awt.BasicStroke;
import java.awt.BorderLayout;
import java.awt.Color;
import java.awt.Cursor;
import java.awt.Desktop;
import java.awt.Dimension;
import java.awt.FlowLayout;
import java.awt.Font;
import java.awt.Graphics2D;
import java.awt.GridBagLayout;
import java.awt.RenderingHints;
import java.awt.event.FocusAdapter;
import java.awt.event.FocusEvent;
import java.awt.event.MouseAdapter;
import java.awt.event.MouseEvent;
import java.awt.event.WindowAdapter;
import java.awt.event.WindowEvent;
import java.awt.geom.Path2D;
import java.awt.geom.Point2D;
import java.net.URI;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;

public class CnefePostalCodeOrganizerDialog extends JDialog implements DataSelectionListener {

    private static final String MANUAL_URL = "https://cnefe.mapaslivre.com.br/tutoriais/pdf/ceps_manual.pdf";
    private static final String DEFAULT_SOURCE_VALUE = "CNEFE 2022 / IBGE";
    private static final Pattern STRICT_CEP_PATTERN = Pattern.compile("^\\d{5}-\\d{3}$");

    private static final String KEY_GENERAL = "postal_code";
    private static final String KEY_EVEN = "postal_code:side:even";
    private static final String KEY_ODD = "postal_code:side:odd";
    private static final String KEY_LEFT = "postal_code:left";
    private static final String KEY_RIGHT = "postal_code:right";

    private static final String[] ALL_CEP_KEYS = {
        KEY_GENERAL, KEY_EVEN, KEY_ODD, KEY_LEFT, KEY_RIGHT
    };

    private enum HighlightSide {
        NONE, LEFT, RIGHT
    }

    private static CnefePostalCodeOrganizerDialog activeInstance;

    private final JLabel selectionStatusLabel = new JLabel();
    private final JLabel scopeWarningLabel = new JLabel();
    private final JLabel multiSchemeWarningLabel = new JLabel();

    private final JTabbedPane tabbedPane = new JTabbedPane();

    // Aba 1: Geral (postal_code)
    private final JTextField generalField = new JTextField(28);

    // Aba 2: Par / Ímpar
    private final JTextField evenField = new JTextField(24);
    private final JTextField oddField = new JTextField(24);
    private final JButton suggestEvenOddBtn = new JButton("Sugerir por último dígito");

    // Aba 3: Esquerda / Direita
    private final JTextField leftField = new JTextField(24);
    private final JTextField rightField = new JTextField(24);
    private final JButton swapLeftRightBtn = new JButton("Inverter Left ↔ Right");

    // Opções de combinação e source:*
    private final JCheckBox allowMultipleSchemesCheck = new JCheckBox(
        "Permitir combinar múltiplas tags de CEP simultaneamente (opcional)"
    );
    private final JCheckBox autoSourceCheck = new JCheckBox(
        "Preencher tags source:* automaticamente:", true
    );
    private final JTextField sourceValueField = new JTextField(DEFAULT_SOURCE_VALUE, 20);

    // Pré-visualização com suporte a destaque vermelho para avisos de formato
    private final JTextPane previewPane = new JTextPane();
    private final JButton reloadFromSelectionBtn = new JButton("Ler da seleção");
    private final JButton applyBtn = new JButton("Aplicar nas vias selecionadas");
    private final JButton closeBtn = new JButton("Fechar");

    private final SideGlowPaintable sideGlowPaintable = new SideGlowPaintable();
    private HighlightSide activeHighlightSide = HighlightSide.NONE;
    private boolean internalUpdate = false;

    public static void showDialog() {
        SwingUtilities.invokeLater(() -> {
            if (activeInstance != null && activeInstance.isDisplayable()) {
                activeInstance.toFront();
                activeInstance.requestFocus();
                activeInstance.loadFromCurrentSelection();
                return;
            }
            activeInstance = new CnefePostalCodeOrganizerDialog();
            activeInstance.setVisible(true);
        });
    }

    private CnefePostalCodeOrganizerDialog() {
        super(MainApplication.getMainFrame(), "Organizador de múltiplos CEPs por Via — CNEFE 2022", ModalityType.MODELESS);
        buildUi();
        wireEvents();

        SelectionEventManager.getInstance().addSelectionListener(this);
        addWindowListener(new WindowAdapter() {
            @Override
            public void windowClosed(WindowEvent e) {
                cleanupMapHighlight();
                SelectionEventManager.getInstance().removeSelectionListener(CnefePostalCodeOrganizerDialog.this);
                if (activeInstance == CnefePostalCodeOrganizerDialog.this) {
                    activeInstance = null;
                }
            }

            @Override
            public void windowClosing(WindowEvent e) {
                cleanupMapHighlight();
                dispose();
            }
        });

        loadFromCurrentSelection();
        pack();
        setMinimumSize(new Dimension(560, 520));
        setLocationRelativeTo(MainApplication.getMainFrame());
    }

    private void buildUi() {
        JPanel root = new JPanel(new BorderLayout(8, 8));
        root.setBorder(BorderFactory.createEmptyBorder(10, 10, 10, 10));

        // Topo: status da seleção + link para manual PDF
        JPanel topPanel = new JPanel(new GridBagLayout());
        topPanel.setBorder(BorderFactory.createTitledBorder("Seleção e referência"));

        selectionStatusLabel.setFont(selectionStatusLabel.getFont().deriveFont(Font.BOLD));
        scopeWarningLabel.setForeground(new Color(180, 95, 0));
        scopeWarningLabel.setVisible(false);

        JLabel manualLinkLabel = new JLabel(
            "<html>Manual de CEPs (PDF): <a href=\"\">" + MANUAL_URL + "</a></html>"
        );
        manualLinkLabel.setCursor(Cursor.getPredefinedCursor(Cursor.HAND_CURSOR));
        manualLinkLabel.setToolTipText("Clique para abrir o manual em PDF no navegador");
        manualLinkLabel.addMouseListener(new MouseAdapter() {
            @Override
            public void mouseClicked(MouseEvent e) {
                openManualPdf();
            }
        });

        topPanel.add(selectionStatusLabel, GBC.eol().fill(GBC.HORIZONTAL).insets(4, 2, 4, 2));
        topPanel.add(scopeWarningLabel, GBC.eol().fill(GBC.HORIZONTAL).insets(4, 0, 4, 2));
        topPanel.add(manualLinkLabel, GBC.eol().fill(GBC.HORIZONTAL).insets(4, 2, 4, 2));
        root.add(topPanel, BorderLayout.NORTH);

        // Corpo central
        JPanel centerPanel = new JPanel(new GridBagLayout());

        // Aba 1: Geral (postal_code)
        JPanel tabGeneral = new JPanel(new GridBagLayout());
        tabGeneral.setBorder(BorderFactory.createEmptyBorder(6, 6, 6, 6));
        tabGeneral.add(
            new JLabel(
                "<html><b>Quando usar:</b> na dúvida de onde começa/termina cada CEP ou de qual lado fica. E, naturalmente, quando o CEP for para toda a rua, independente de lado ou trecho.<br>"
                    + "Digite os CEPs separados por <b>ponto-e-vírgula (;)</b>, ex.: <code>96501-466;96501-332</code>.</html>"
            ),
            GBC.eol().fill(GBC.HORIZONTAL).insets(0, 0, 0, 8)
        );
        tabGeneral.add(new JLabel("CEPs (postal_code):"), GBC.std().insets(0, 2, 6, 4));
        generalField.setToolTipText("Separe múltiplos CEPs com ponto-e-vírgula (;). Formato padrão: 00000-000");
        tabGeneral.add(generalField, GBC.eol().fill(GBC.HORIZONTAL).weight(1.0, 0.0).insets(0, 2, 0, 4));

        // Aba 2: Par / Ímpar
        JPanel tabEvenOdd = new JPanel(new GridBagLayout());
        tabEvenOdd.setBorder(BorderFactory.createEmptyBorder(6, 6, 6, 6));
        tabEvenOdd.add(
            new JLabel(
                "<html><b>Quando usar:</b> quando os CEPs se dividem por lado par/ímpar. Não quebra se inverter o sentido da via.<br>"
                    + "Separe vários CEPs do mesmo lado com <b>ponto-e-vírgula (;)</b>.</html>"
            ),
            GBC.eol().fill(GBC.HORIZONTAL).insets(0, 0, 0, 8)
        );
        tabEvenOdd.add(new JLabel("Lado Par (postal_code:side:even):"), GBC.std().insets(0, 2, 6, 4));
        tabEvenOdd.add(evenField, GBC.eol().fill(GBC.HORIZONTAL).weight(1.0, 0.0).insets(0, 2, 0, 4));

        tabEvenOdd.add(new JLabel("Lado Ímpar (postal_code:side:odd):"), GBC.std().insets(0, 2, 6, 6));
        tabEvenOdd.add(oddField, GBC.eol().fill(GBC.HORIZONTAL).weight(1.0, 0.0).insets(0, 2, 0, 6));

        suggestEvenOddBtn.setToolTipText(
            "Separa os CEPs informados aqui (ou de postal_code se ambos estiverem vazios): final par vai para 'even' e final ímpar para 'odd'"
        );
        tabEvenOdd.add(suggestEvenOddBtn, GBC.eol().anchor(GBC.WEST));

        // Aba 3: Esquerda / Direita
        JPanel tabLeftRight = new JPanel(new GridBagLayout());
        tabLeftRight.setBorder(BorderFactory.createEmptyBorder(6, 6, 6, 6));
        tabLeftRight.add(
            new JLabel(
                "<html><b>Quando usar:</b> por lado esquerdo/direito conforme o sentido desenhado na via. "
                    + "Clicar nos campos acende um brilho no mapa indicando o lado.</html>"
            ),
            GBC.eol().fill(GBC.HORIZONTAL).insets(0, 0, 0, 8)
        );
        tabLeftRight.add(new JLabel("Lado Esquerdo (postal_code:left):"), GBC.std().insets(0, 2, 6, 4));
        tabLeftRight.add(leftField, GBC.eol().fill(GBC.HORIZONTAL).weight(1.0, 0.0).insets(0, 2, 0, 4));

        tabLeftRight.add(new JLabel("Lado Direito (postal_code:right):"), GBC.std().insets(0, 2, 6, 6));
        tabLeftRight.add(rightField, GBC.eol().fill(GBC.HORIZONTAL).weight(1.0, 0.0).insets(0, 2, 0, 6));

        tabLeftRight.add(swapLeftRightBtn, GBC.eol().anchor(GBC.WEST));

        tabbedPane.addTab("1. Geral (postal_code)", tabGeneral);
        tabbedPane.addTab("2. Par / Ímpar", tabEvenOdd);
        tabbedPane.addTab("3. Esquerda / Direita", tabLeftRight);

        centerPanel.add(tabbedPane, GBC.eol().fill(GBC.HORIZONTAL).weight(1.0, 0.0).insets(0, 0, 0, 6));

        // Combinação opcional + aviso suave
        centerPanel.add(allowMultipleSchemesCheck, GBC.eol().fill(GBC.HORIZONTAL).insets(0, 0, 0, 2));
        multiSchemeWarningLabel.setForeground(new Color(170, 90, 0));
        multiSchemeWarningLabel.setText(
            "<html>⚠ Mais de um esquema ativo ao mesmo tempo. Verifique se o uso combinado faz sentido.</html>"
        );
        multiSchemeWarningLabel.setVisible(false);
        centerPanel.add(multiSchemeWarningLabel, GBC.eol().fill(GBC.HORIZONTAL).insets(18, 0, 0, 6));

        // Linha de source:*
        JPanel sourceRow = new JPanel(new FlowLayout(FlowLayout.LEFT, 4, 0));
        sourceRow.add(autoSourceCheck);
        sourceRow.add(sourceValueField);
        centerPanel.add(sourceRow, GBC.eol().fill(GBC.HORIZONTAL).insets(0, 2, 0, 6));

        // Pré-visualização
        previewPane.setEditable(false);
        previewPane.setFont(new Font(Font.MONOSPACED, Font.PLAIN, 12));
        previewPane.setBackground(UIManager.getColor("Panel.background"));
        JScrollPane previewScroll = new JScrollPane(previewPane);
        previewScroll.setPreferredSize(new Dimension(480, 125));
        previewScroll.setBorder(BorderFactory.createTitledBorder("Pré-visualização das tags que serão gravadas/atualizadas"));
        centerPanel.add(previewScroll, GBC.eol().fill(GBC.BOTH).weight(1.0, 1.0));

        root.add(centerPanel, BorderLayout.CENTER);

        // Rodapé
        JPanel footerPanel = new JPanel(new FlowLayout(FlowLayout.RIGHT, 6, 0));
        footerPanel.add(reloadFromSelectionBtn);
        footerPanel.add(applyBtn);
        footerPanel.add(closeBtn);
        root.add(footerPanel, BorderLayout.SOUTH);

        setContentPane(root);
    }

    private void wireEvents() {
        DocumentListener refreshListener = new DocumentListener() {
            @Override
            public void insertUpdate(DocumentEvent e) {
                onInputChanged();
            }

            @Override
            public void removeUpdate(DocumentEvent e) {
                onInputChanged();
            }

            @Override
            public void changedUpdate(DocumentEvent e) {
                onInputChanged();
            }
        };

        generalField.getDocument().addDocumentListener(refreshListener);
        evenField.getDocument().addDocumentListener(refreshListener);
        oddField.getDocument().addDocumentListener(refreshListener);
        leftField.getDocument().addDocumentListener(refreshListener);
        rightField.getDocument().addDocumentListener(refreshListener);
        sourceValueField.getDocument().addDocumentListener(refreshListener);

        // Destaque luminoso no mapa ao clicar / focar em Lado Esquerdo ou Lado Direito
        leftField.addMouseListener(new MouseAdapter() {
            @Override
            public void mousePressed(MouseEvent e) {
                setMapHighlightSide(HighlightSide.LEFT);
            }
        });
        leftField.addFocusListener(new FocusAdapter() {
            @Override
            public void focusGained(FocusEvent e) {
                setMapHighlightSide(HighlightSide.LEFT);
            }

            @Override
            public void focusLost(FocusEvent e) {
                SwingUtilities.invokeLater(() -> {
                    if (!rightField.hasFocus()) {
                        setMapHighlightSide(HighlightSide.NONE);
                    }
                });
            }
        });

        rightField.addMouseListener(new MouseAdapter() {
            @Override
            public void mousePressed(MouseEvent e) {
                setMapHighlightSide(HighlightSide.RIGHT);
            }
        });
        rightField.addFocusListener(new FocusAdapter() {
            @Override
            public void focusGained(FocusEvent e) {
                setMapHighlightSide(HighlightSide.RIGHT);
            }

            @Override
            public void focusLost(FocusEvent e) {
                SwingUtilities.invokeLater(() -> {
                    if (!leftField.hasFocus()) {
                        setMapHighlightSide(HighlightSide.NONE);
                    }
                });
            }
        });

        tabbedPane.addChangeListener(e -> {
            if (tabbedPane.getSelectedIndex() != 2) {
                setMapHighlightSide(HighlightSide.NONE);
            } else if (leftField.hasFocus()) {
                setMapHighlightSide(HighlightSide.LEFT);
            } else if (rightField.hasFocus()) {
                setMapHighlightSide(HighlightSide.RIGHT);
            }
            onInputChanged();
        });

        allowMultipleSchemesCheck.addActionListener(e -> onInputChanged());
        autoSourceCheck.addActionListener(e -> {
            sourceValueField.setEnabled(autoSourceCheck.isSelected());
            onInputChanged();
        });

        suggestEvenOddBtn.addActionListener(e -> suggestEvenOddFromAvailableCeps());
        swapLeftRightBtn.addActionListener(e -> {
            String tmp = leftField.getText();
            internalUpdate = true;
            leftField.setText(rightField.getText());
            rightField.setText(tmp);
            internalUpdate = false;
            onInputChanged();
        });

        reloadFromSelectionBtn.addActionListener(e -> loadFromCurrentSelection());
        applyBtn.addActionListener(e -> applyChanges());
        closeBtn.addActionListener(e -> {
            cleanupMapHighlight();
            dispose();
        });
    }

    @Override
    public void selectionChanged(SelectionChangeEvent event) {
        SwingUtilities.invokeLater(() -> {
            updateSelectionHeaderOnly();
            repaintMapView();
        });
    }

    private void setMapHighlightSide(HighlightSide side) {
        this.activeHighlightSide = side;
        MapView mv = getMapView();
        if (mv == null) {
            return;
        }
        if (side == HighlightSide.NONE) {
            mv.removeTemporaryLayer(sideGlowPaintable);
        } else {
            mv.removeTemporaryLayer(sideGlowPaintable);
            mv.addTemporaryLayer(sideGlowPaintable);
        }
        mv.repaint();
    }

    private void cleanupMapHighlight() {
        this.activeHighlightSide = HighlightSide.NONE;
        MapView mv = getMapView();
        if (mv != null) {
            mv.removeTemporaryLayer(sideGlowPaintable);
            mv.repaint();
        }
    }

    private void repaintMapView() {
        MapView mv = getMapView();
        if (mv != null && activeHighlightSide != HighlightSide.NONE) {
            mv.repaint();
        }
    }

    private static MapView getMapView() {
        if (MainApplication.getMap() != null && MainApplication.getMap().mapView != null) {
            return MainApplication.getMap().mapView;
        }
        return null;
    }

    private void openManualPdf() {
        try {
            if (Desktop.isDesktopSupported() && Desktop.getDesktop().isSupported(Desktop.Action.BROWSE)) {
                Desktop.getDesktop().browse(new URI(MANUAL_URL));
            } else {
                new Notification("Manual disponível em: " + MANUAL_URL)
                    .setIcon(JOptionPane.INFORMATION_MESSAGE)
                    .show();
            }
        } catch (Exception ex) {
            Logging.warn("CNEFE 2022: não foi possível abrir o manual em PDF: " + ex.getMessage());
            new Notification("Acesse o manual em: " + MANUAL_URL)
                .setIcon(JOptionPane.INFORMATION_MESSAGE)
                .show();
        }
    }

    private List<Way> getSelectedEligibleWays() {
        DataSet ds = MainApplication.getLayerManager().getActiveDataSet();
        if (ds == null) {
            return Collections.emptyList();
        }
        List<Way> result = new ArrayList<>();
        for (OsmPrimitive p : ds.getSelected()) {
            if (CnefePostalCodeOrganizerAction.isEligibleHighwayWay(p)) {
                result.add((Way) p);
            }
        }
        return result;
    }

    private void updateSelectionHeaderOnly() {
        DataSet ds = MainApplication.getLayerManager().getActiveDataSet();
        if (ds == null) {
            selectionStatusLabel.setText("Nenhuma camada de dados ativa.");
            scopeWarningLabel.setVisible(false);
            applyBtn.setEnabled(false);
            return;
        }
        Collection<OsmPrimitive> selected = ds.getSelected();
        List<Way> ways = getSelectedEligibleWays();
        int ignoredCount = selected.size() - ways.size();

        if (ways.isEmpty()) {
            selectionStatusLabel.setText("Nenhuma via (highway=*) selecionada.");
        } else if (ways.size() == 1) {
            String wName = ways.get(0).get("name");
            selectionStatusLabel.setText(
                "1 via selecionada" + (wName != null ? " (" + wName + ")" : "") + "."
            );
        } else {
            selectionStatusLabel.setText(ways.size() + " vias selecionadas.");
        }

        if (ignoredCount > 0) {
            scopeWarningLabel.setText(
                "Ignorando " + ignoredCount + " objeto(s) selecionado(s) que não são vias highway=*."
            );
            scopeWarningLabel.setVisible(true);
        } else {
            scopeWarningLabel.setVisible(false);
        }

        refreshPreviewAndApplyState();
    }

    private void loadFromCurrentSelection() {
        updateSelectionHeaderOnly();
        List<Way> ways = getSelectedEligibleWays();
        if (ways.isEmpty()) {
            return;
        }

        Set<String> generalCeps = new LinkedHashSet<>();
        Set<String> evenCeps = new LinkedHashSet<>();
        Set<String> oddCeps = new LinkedHashSet<>();
        Set<String> leftCeps = new LinkedHashSet<>();
        Set<String> rightCeps = new LinkedHashSet<>();
        String detectedSource = null;

        for (Way w : ways) {
            generalCeps.addAll(splitRawTokens(w.get(KEY_GENERAL)));
            evenCeps.addAll(splitRawTokens(w.get(KEY_EVEN)));
            oddCeps.addAll(splitRawTokens(w.get(KEY_ODD)));
            leftCeps.addAll(splitRawTokens(w.get(KEY_LEFT)));
            rightCeps.addAll(splitRawTokens(w.get(KEY_RIGHT)));

            for (String k : ALL_CEP_KEYS) {
                String src = w.get("source:" + k);
                if (src != null && !src.trim().isEmpty()) {
                    detectedSource = src.trim();
                    break;
                }
            }
        }

        internalUpdate = true;
        generalField.setText(String.join(";", generalCeps));
        evenField.setText(String.join(";", evenCeps));
        oddField.setText(String.join(";", oddCeps));
        leftField.setText(String.join(";", leftCeps));
        rightField.setText(String.join(";", rightCeps));
        sourceValueField.setText(detectedSource != null ? detectedSource : DEFAULT_SOURCE_VALUE);

        int activeSchemes = 0;
        if (!generalCeps.isEmpty()) activeSchemes++;
        if (!evenCeps.isEmpty() || !oddCeps.isEmpty()) activeSchemes++;
        if (!leftCeps.isEmpty() || !rightCeps.isEmpty()) activeSchemes++;

        allowMultipleSchemesCheck.setSelected(activeSchemes > 1);
        if (activeSchemes == 1) {
            if (!evenCeps.isEmpty() || !oddCeps.isEmpty()) {
                tabbedPane.setSelectedIndex(1);
            } else if (!leftCeps.isEmpty() || !rightCeps.isEmpty()) {
                tabbedPane.setSelectedIndex(2);
            } else {
                tabbedPane.setSelectedIndex(0);
            }
        }
        internalUpdate = false;
        onInputChanged();
    }

    private void suggestEvenOddFromAvailableCeps() {
        LinkedHashSet<String> pool = new LinkedHashSet<>();
        pool.addAll(splitRawTokens(evenField.getText()));
        pool.addAll(splitRawTokens(oddField.getText()));

        // Se ambos os campos Par/Ímpar estiverem vazios, lê apenas postal_code das vias selecionadas
        if (pool.isEmpty()) {
            for (Way w : getSelectedEligibleWays()) {
                pool.addAll(splitRawTokens(w.get(KEY_GENERAL)));
            }
        }

        if (pool.isEmpty()) {
            JOptionPane.showMessageDialog(
                this,
                "Preencha CEPs nos campos Par/Ímpar ou tenha postal_code nas vias selecionadas para sugerir.",
                "Sem CEPs para sugerir",
                JOptionPane.INFORMATION_MESSAGE
            );
            return;
        }

        LinkedHashSet<String> evens = new LinkedHashSet<>();
        LinkedHashSet<String> odds = new LinkedHashSet<>();
        List<String> ignoredNotices = new ArrayList<>();

        for (String token : pool) {
            String digits = token.replaceAll("\\D", "");
            if (digits.isEmpty()) {
                continue;
            }
            String formatted = formatCepForOutput(token, ignoredNotices);
            int lastDigit = Character.digit(digits.charAt(digits.length() - 1), 10);
            if (lastDigit % 2 == 0) {
                evens.add(formatted);
            } else {
                odds.add(formatted);
            }
        }

        internalUpdate = true;
        evenField.setText(String.join(";", evens));
        oddField.setText(String.join(";", odds));
        internalUpdate = false;
        onInputChanged();
    }

    private void onInputChanged() {
        if (internalUpdate) {
            return;
        }
        refreshPreviewAndApplyState();
    }

    private static List<String> splitRawTokens(String raw) {
        if (raw == null || raw.trim().isEmpty()) {
            return Collections.emptyList();
        }
        String[] parts = raw.split(";");
        List<String> out = new ArrayList<>();
        for (String p : parts) {
            String trimmed = p.trim();
            if (!trimmed.isEmpty()) {
                out.add(trimmed);
            }
        }
        return out;
    }

    /**
     * Valida e formata um CEP:
     * - 8 dígitos: ajusta automaticamente para 00000-000.
     * - Menos ou mais de 8 dígitos: registra aviso de formato e mantém o valor para salvar mesmo assim.
     */
    private static String formatCepForOutput(String rawToken, List<String> shortOrNonStandardNotices) {
        String trimmed = rawToken.trim();
        String digits = trimmed.replaceAll("\\D", "");

        if (digits.length() == 8) {
            String formatted = digits.substring(0, 5) + "-" + digits.substring(5);
            return STRICT_CEP_PATTERN.matcher(formatted).matches() ? formatted : trimmed;
        }

        if (digits.length() < 8) {
            shortOrNonStandardNotices.add(
                "CEP \"" + trimmed + "\" possui menos de 8 dígitos (" + digits.length()
                    + "); será salvo mesmo assim."
            );
        } else {
            shortOrNonStandardNotices.add(
                "CEP \"" + trimmed + "\" possui " + digits.length()
                    + " dígitos (esperado 8); será salvo mesmo assim."
            );
        }
        return trimmed;
    }

    private String processField(String rawField, List<String> notices) {
        List<String> tokens = splitRawTokens(rawField);
        if (tokens.isEmpty()) {
            return null;
        }
        LinkedHashSet<String> deduplicated = new LinkedHashSet<>();
        for (String tok : tokens) {
            String normalized = formatCepForOutput(tok, notices);
            deduplicated.add(normalized);
        }
        return deduplicated.isEmpty() ? null : String.join(";", deduplicated);
    }

    private Map<String, String> buildTargetTagMap(List<String> notices) {
        Map<String, String> result = new LinkedHashMap<>();
        boolean combineAll = allowMultipleSchemesCheck.isSelected();
        int tabIdx = tabbedPane.getSelectedIndex();

        boolean useGeneral = combineAll || tabIdx == 0;
        boolean useEvenOdd = combineAll || tabIdx == 1;
        boolean useLeftRight = combineAll || tabIdx == 2;

        String generalVal = useGeneral ? processField(generalField.getText(), notices) : null;
        String evenVal = useEvenOdd ? processField(evenField.getText(), notices) : null;
        String oddVal = useEvenOdd ? processField(oddField.getText(), notices) : null;
        String leftVal = useLeftRight ? processField(leftField.getText(), notices) : null;
        String rightVal = useLeftRight ? processField(rightField.getText(), notices) : null;

        int schemesWithData = 0;
        if (generalVal != null) schemesWithData++;
        if (evenVal != null || oddVal != null) schemesWithData++;
        if (leftVal != null || rightVal != null) schemesWithData++;
        multiSchemeWarningLabel.setVisible(combineAll && schemesWithData > 1);

        putCepAndSourceIfPresent(result, KEY_GENERAL, generalVal);
        putCepAndSourceIfPresent(result, KEY_EVEN, evenVal);
        putCepAndSourceIfPresent(result, KEY_ODD, oddVal);
        putCepAndSourceIfPresent(result, KEY_LEFT, leftVal);
        putCepAndSourceIfPresent(result, KEY_RIGHT, rightVal);

        return result;
    }

    private void putCepAndSourceIfPresent(Map<String, String> target, String key, String value) {
        if (value == null || value.isEmpty()) {
            return;
        }
        target.put(key, value);
        if (autoSourceCheck.isSelected()) {
            String srcText = sourceValueField.getText().trim();
            target.put("source:" + key, srcText.isEmpty() ? DEFAULT_SOURCE_VALUE : srcText);
        }
    }

    private void refreshPreviewAndApplyState() {
        List<String> notices = new ArrayList<>();
        Map<String, String> tags = buildTargetTagMap(notices);

        StyledDocument doc = previewPane.getStyledDocument();
        SimpleAttributeSet normalStyle = new SimpleAttributeSet();
        Color defaultFg = UIManager.getColor("TextPane.foreground");
        StyleConstants.setForeground(normalStyle, defaultFg != null ? defaultFg : Color.DARK_GRAY);

        SimpleAttributeSet redWarningStyle = new SimpleAttributeSet();
        StyleConstants.setForeground(redWarningStyle, new Color(195, 25, 25));
        StyleConstants.setBold(redWarningStyle, true);

        try {
            doc.remove(0, doc.getLength());

            StringBuilder previewText = new StringBuilder();
            for (Map.Entry<String, String> entry : tags.entrySet()) {
                previewText.append(entry.getKey()).append("=").append(entry.getValue()).append("\n");
            }
            if (tags.isEmpty() && notices.isEmpty()) {
                previewText.append("(Preencha um campo de CEP para adicionar/atualizar tags sem apagar outras tags da via.)");
            }

            if (previewText.length() > 0) {
                doc.insertString(doc.getLength(), previewText.toString(), normalStyle);
            }

            if (!notices.isEmpty()) {
                doc.insertString(doc.getLength(), "\nAvisos de formato de CEP:\n", redWarningStyle);
                for (String n : notices) {
                    doc.insertString(doc.getLength(), "• " + n + "\n", redWarningStyle);
                }
            }
        } catch (BadLocationException ignored) {
            // Ignora falha de inserção em documento
        }

        previewPane.setCaretPosition(0);

        boolean hasEligibleWays = !getSelectedEligibleWays().isEmpty();
        applyBtn.setEnabled(hasEligibleWays && !tags.isEmpty());
    }

    private void applyChanges() {
        List<Way> ways = getSelectedEligibleWays();
        if (ways.isEmpty()) {
            return;
        }

        List<String> notices = new ArrayList<>();
        Map<String, String> targetTags = buildTargetTagMap(notices);
        if (targetTags.isEmpty()) {
            return;
        }

        // Preserva todas as outras tags da via: altera apenas as chaves presentes em targetTags
        List<Command> commands = new ArrayList<>();
        for (Map.Entry<String, String> entry : targetTags.entrySet()) {
            String key = entry.getKey();
            String newValue = entry.getValue();

            List<OsmPrimitive> targetsForThisKey = new ArrayList<>();
            for (Way w : ways) {
                if (!newValue.equals(w.get(key))) {
                    targetsForThisKey.add(w);
                }
            }

            if (!targetsForThisKey.isEmpty()) {
                commands.add(new ChangePropertyCommand(targetsForThisKey, key, newValue));
            }
        }

        if (commands.isEmpty()) {
            new Notification("As vias selecionadas já possuem exatamente esses valores.")
                .setIcon(JOptionPane.INFORMATION_MESSAGE)
                .show();
            return;
        }

        UndoRedoHandler.getInstance().add(
            new SequenceCommand("Organizar CEPs (" + ways.size() + " via(s))", commands)
        );

        if (!notices.isEmpty()) {
            new Notification(
                "CEPs salvos em " + ways.size() + " via(s) com aviso: " + String.join(" | ", notices)
            )
                .setIcon(JOptionPane.WARNING_MESSAGE)
                .show();
        } else {
            new Notification("Tags de CEP atualizadas em " + ways.size() + " via(s).")
                .setIcon(JOptionPane.INFORMATION_MESSAGE)
                .show();
        }
    }

    /**
     * Desenha um efeito de luz no lado esquerdo ou direito (conforme direção da via)
     * nas vias selecionadas quando o usuário clica/foca em Lado Esquerdo ou Lado Direito.
     */
    private final class SideGlowPaintable implements MapViewPaintable {

        @Override
        public void paint(Graphics2D g, MapView mv, Bounds bbox) {
            if (activeHighlightSide == HighlightSide.NONE || mv == null) {
                return;
            }
            List<Way> ways = getSelectedEligibleWays();
            if (ways.isEmpty()) {
                return;
            }

            Graphics2D g2 = (Graphics2D) g.create();
            try {
                g2.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);

                Color glowColor = (activeHighlightSide == HighlightSide.LEFT)
                    ? new Color(0, 210, 255)   // ciano luminoso para esquerda
                    : new Color(255, 190, 0);   // âmbar luminoso para direita

                double sideSign = (activeHighlightSide == HighlightSide.LEFT) ? -1.0 : 1.0;
                double offsetPx = 10.0;

                for (Way way : ways) {
                    List<Node> nodes = way.getNodes();
                    if (nodes.size() < 2) {
                        continue;
                    }

                    Path2D.Double offsetPath = new Path2D.Double();
                    boolean started = false;

                    for (int i = 0; i < nodes.size() - 1; i++) {
                        Node n1 = nodes.get(i);
                        Node n2 = nodes.get(i + 1);
                        EastNorth en1 = n1.getEastNorth();
                        EastNorth en2 = n2.getEastNorth();
                        if (en1 == null || en2 == null) {
                            continue;
                        }

                        Point2D p1 = mv.getPoint2D(en1);
                        Point2D p2 = mv.getPoint2D(en2);

                        double dx = p2.getX() - p1.getX();
                        double dy = p2.getY() - p1.getY();
                        double len = Math.hypot(dx, dy);
                        if (len < 1e-6) {
                            continue;
                        }

                        // Em coordenadas de tela (Y cresce para baixo), vetor normal à direita é (-dy/len, dx/len);
                        // à esquerda é (dy/len, -dx/len).
                        double nx = (sideSign > 0) ? (-dy / len) : (dy / len);
                        double ny = (sideSign > 0) ? (dx / len) : (-dx / len);

                        double x1 = p1.getX() + nx * offsetPx;
                        double y1 = p1.getY() + ny * offsetPx;
                        double x2 = p2.getX() + nx * offsetPx;
                        double y2 = p2.getY() + ny * offsetPx;

                        if (!started) {
                            offsetPath.moveTo(x1, y1);
                            started = true;
                        } else {
                            offsetPath.lineTo(x1, y1);
                        }
                        offsetPath.lineTo(x2, y2);
                    }

                    if (!started) {
                        continue;
                    }

                    float[] widths = {18f, 11f, 6f, 2.5f};
                    float[] alphas = {0.14f, 0.28f, 0.55f, 0.95f};

                    for (int k = 0; k < widths.length; k++) {
                        g2.setComposite(AlphaComposite.getInstance(AlphaComposite.SRC_OVER, alphas[k]));
                        g2.setColor(glowColor);
                        g2.setStroke(new BasicStroke(
                            widths[k],
                            BasicStroke.CAP_ROUND,
                            BasicStroke.JOIN_ROUND
                        ));
                        g2.draw(offsetPath);
                    }
                }
            } finally {
                g2.dispose();
            }
        }
    }
}
