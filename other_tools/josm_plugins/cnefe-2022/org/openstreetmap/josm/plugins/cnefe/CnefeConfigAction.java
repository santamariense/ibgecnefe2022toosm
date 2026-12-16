package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.spi.preferences.Config;

import javax.swing.*;
import javax.swing.border.Border;
import javax.swing.border.TitledBorder;
import java.awt.*;
import java.awt.event.ActionEvent;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.atomic.AtomicInteger;

public class CnefeConfigAction extends JosmAction {
    private static final CnefeConfigAction INSTANCE = new CnefeConfigAction();

    public static final String PREF_DISTANCE = "plugins.cnefe.distance.threshold";
    public static final String PREF_CHECK_DUPLICATE_IBGE = "plugins.cnefe.check.duplicate.ibge";
    public static final String PREF_REQUIRE_IBGE_ON_102_103 = "plugins.cnefe.require.ibge.102.103";

    public static final String PREF_PLACE_FAR_METERS = "plugins.cnefe.places.far_meters";
    public static final String PREF_PLACE_LIVE = "plugins.cnefe.places.live";
    public static final String PREF_MVT_URL = "plugins.cnefe.mvt.url";

    private static final Color SECTION_COLOR_A = new Color(0x3B, 0x7A, 0x9E);
    private static final Color SECTION_COLOR_B = new Color(0xB8, 0x7A, 0x28);

    private CnefeConfigAction() {
        super(
            "Configurações do Plugin CNEFE 2022...",
            null,
            "Configura opções do plugin e do Validador CNEFE 2022",
            null,
            false
        );
    }

    public static CnefeConfigAction getInstance() {
        return INSTANCE;
    }

    private static Border createAlternatingSectionBorder(String title, int sectionIndex) {
        Color borderColor = (sectionIndex % 2 == 0) ? SECTION_COLOR_A : SECTION_COLOR_B;
        Border line = BorderFactory.createLineBorder(borderColor, 2, true);
        TitledBorder titled = BorderFactory.createTitledBorder(
            line,
            title,
            TitledBorder.LEFT,
            TitledBorder.TOP,
            null,
            borderColor
        );
        titled.setTitleFont(titled.getTitleFont().deriveFont(Font.BOLD));
        Border padding = BorderFactory.createEmptyBorder(4, 8, 6, 8);
        return BorderFactory.createCompoundBorder(titled, padding);
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        double currentDistance = Config.getPref().getDouble(PREF_DISTANCE, 30.0);
        boolean checkDuplicateIbge = Config.getPref().getBoolean(PREF_CHECK_DUPLICATE_IBGE, false);
        boolean requireIbgeOn102And103 = Config.getPref().getBoolean(PREF_REQUIRE_IBGE_ON_102_103, true);

        double currentFarMeters = Config.getPref().getDouble(PREF_PLACE_FAR_METERS, 3000.0);
        boolean currentLive = Config.getPref().getBoolean(PREF_PLACE_LIVE, true);
        String currentMvtUrl = Config.getPref().get(PREF_MVT_URL, "");
        boolean currentAutoSyncMvt = CnefeMvtTokenSync.isAutoSyncEnabled();
        boolean currentAutoUpdate = CnefeAutoUpdater.isAutoUpdateEnabled();
        Set<String> enabledToolbarIds = CnefePlugin.getEnabledToolbarActionIds();

        JPanel mainPanel = new JPanel();
        mainPanel.setLayout(new BoxLayout(mainPanel, BoxLayout.Y_AXIS));
        mainPanel.setBorder(BorderFactory.createEmptyBorder(6, 6, 6, 6));

        int sectionIdx = 0;

        // 1. Distância de proximidade (POIs / endereços)
        JPanel distancePanel = new JPanel(new BorderLayout(5, 5));
        distancePanel.setBorder(createAlternatingSectionBorder(" Distância de Proximidade - Validação de POIs ", sectionIdx++));

        int initialSliderVal = Math.max(0, Math.min(1000, (int) Math.round(currentDistance)));
        JLabel distanceLabel = new JLabel(String.format("Distância limite (metros)(padrão:30): %d", initialSliderVal));
        JSlider slider = new JSlider(0, 1000, initialSliderVal);
        slider.setMajorTickSpacing(200);
        slider.setMinorTickSpacing(50);
        slider.setPaintTicks(true);
        slider.setPaintLabels(true);

        slider.addChangeListener(event ->
            distanceLabel.setText(String.format("Distância limite (metros)(padrão:30): %d", slider.getValue()))
        );

        distancePanel.add(distanceLabel, BorderLayout.NORTH);
        distancePanel.add(slider, BorderLayout.CENTER);

        // 2. Possíveis Nomes de lugares duplicados
        JPanel placesPanel = new JPanel();
        placesPanel.setLayout(new BoxLayout(placesPanel, BoxLayout.Y_AXIS));
        placesPanel.setBorder(createAlternatingSectionBorder(" Possíveis Nomes de lugares duplicados ", sectionIdx++));

        JPanel farRow = new JPanel(new FlowLayout(FlowLayout.LEFT, 4, 2));
        farRow.add(new JLabel("Raio para nomes iguais ou similares (metros):"));
        int initialFarVal = Math.max(100, Math.min(100000, (int) Math.round(currentFarMeters)));
        JSpinner farSpinner = new JSpinner(new SpinnerNumberModel(initialFarVal, 100, 100000, 100));
        farRow.add(farSpinner);

        JCheckBox liveBox = new JCheckBox(
            "Ativar notificações em tempo real para possíveis nomes de lugares duplicados",
            currentLive
        );

        placesPanel.add(farRow);
        placesPanel.add(liveBox);

        // 3. Regras de Nomes Similares (102) e Proximidade/Tags Comuns (103)
        JPanel requireIbgePanel = new JPanel(new BorderLayout(5, 4));
        requireIbgePanel.setBorder(createAlternatingSectionBorder(" Regras de Nomes Similares e Tags Comuns (102 e 103) ", sectionIdx++));

        JCheckBox requireIbgeBox = new JCheckBox(
            "Exigir que apenas um item da dupla tenha IBGE:COD_UNICO_ENDERECO (e o outro não)",
            requireIbgeOn102And103
        );

        JLabel requireIbgeInfo = new JLabel(
            "<html><body style='width: 420px;'>" +
            "Ativado por padrão. Só gera aviso de nomes similares ou proximidade com tags comuns quando " +
            "<b>exatamente um</b> objeto tem <b>IBGE:COD_UNICO_ENDERECO</b> e o outro não. " +
            "Desmarque para deixar a comparação livre entre quaisquer pares próximos." +
            "</body></html>"
        );
        requireIbgeInfo.setFont(requireIbgeInfo.getFont().deriveFont(Font.PLAIN, 11.5f));

        requireIbgePanel.add(requireIbgeBox, BorderLayout.NORTH);
        requireIbgePanel.add(requireIbgeInfo, BorderLayout.CENTER);

        // 4. Botões na Barra de Ferramentas
        JPanel toolbarPanel = new JPanel();
        toolbarPanel.setLayout(new BoxLayout(toolbarPanel, BoxLayout.Y_AXIS));
        toolbarPanel.setBorder(createAlternatingSectionBorder(" Botões da Barra de Ferramentas ", sectionIdx++));

        Map<String, JCheckBox> toolbarCheckboxes = new LinkedHashMap<>();
        List<Action> allToolbarActions = CnefePlugin.getAllToolbarActions();
        for (Action act : allToolbarActions) {
            String id = CnefePlugin.getToolbarActionId(act);
            if (id == null || id.isBlank()) {
                continue;
            }
            String trimmedId = id.trim();
            Object nameObj = act.getValue(Action.NAME);
            String label = (nameObj != null && !nameObj.toString().isBlank())
                ? nameObj.toString().trim()
                : trimmedId;
            JCheckBox cb = new JCheckBox(label, enabledToolbarIds.contains(trimmedId));
            toolbarCheckboxes.put(trimmedId, cb);
            toolbarPanel.add(cb);
        }

        // 5. Camada MVT nas Imagens do JOSM
        JPanel mvtPanel = new JPanel();
        mvtPanel.setLayout(new BoxLayout(mvtPanel, BoxLayout.Y_AXIS));
        mvtPanel.setBorder(createAlternatingSectionBorder(" Camada MVT nas Imagens do JOSM ", sectionIdx++));

        JTextField mvtUrlField = new JTextField(currentMvtUrl, 38);
        mvtUrlField.setToolTipText("URL MVT sincronizada automaticamente com sua conta OSM autenticada no JOSM");

        JButton clearMvtButton = new JButton("Limpar / Remover");
        clearMvtButton.addActionListener(ev -> mvtUrlField.setText(""));

        JPanel mvtInputRow = new JPanel(new BorderLayout(5, 0));
        mvtInputRow.add(mvtUrlField, BorderLayout.CENTER);
        mvtInputRow.add(clearMvtButton, BorderLayout.EAST);

        String cachedUid = CnefeMvtTokenSync.getCachedUid();
        String statusUidText = !cachedUid.isBlank()
            ? "Conta OSM verificada no JOSM (UID: " + cachedUid + ")"
            : "Autenticação OSM via JOSM (verificada automaticamente ao sincronizar)";

        JCheckBox autoSyncMvtBox = new JCheckBox(
            "Sincronizar token aprovado automaticamente ao iniciar o JOSM",
            currentAutoSyncMvt
        );

        JButton syncTokenNowButton = new JButton("Sincronizar agora");
        syncTokenNowButton.addActionListener(ev -> CnefeMvtTokenSync.syncAsync(true));

        JPanel syncRow = new JPanel(new BorderLayout(5, 0));
        syncRow.add(autoSyncMvtBox, BorderLayout.CENTER);
        syncRow.add(syncTokenNowButton, BorderLayout.EAST);

        JLabel uidStatusLabel = new JLabel("<html><small>" + statusUidText + "</small></html>");

        JLabel mvtInfo = new JLabel(
            "<html><body style='width: 420px;'>" +
            "Adiciona ou atualiza automaticamente <b>" + CnefeImageryManager.LAYER_NAME + "</b> " +
            "(<b>mvt[" + CnefeImageryManager.DEFAULT_MAX_ZOOM + "]</b>) usando a conta OSM logada no JOSM. " +
            "Parâmetros <code>z={z}</code> são convertidos para <code>z={zoom}</code>. Deixe em branco para remover." +
            "</body></html>"
        );
        mvtInfo.setFont(mvtInfo.getFont().deriveFont(Font.PLAIN, 11.5f));

        mvtPanel.add(mvtInputRow);
        mvtPanel.add(Box.createVerticalStrut(4));
        mvtPanel.add(syncRow);
        mvtPanel.add(uidStatusLabel);
        mvtPanel.add(Box.createVerticalStrut(2));
        mvtPanel.add(mvtInfo);

        // 6. Atualização Automática do Plugin
        JPanel autoUpdatePanel = new JPanel(new BorderLayout(5, 4));
        autoUpdatePanel.setBorder(createAlternatingSectionBorder(" Atualização Automática do Plugin ", sectionIdx++));

        JCheckBox autoUpdateBox = new JCheckBox(
            "Verificar e baixar novas versões automaticamente ao iniciar o JOSM",
            currentAutoUpdate
        );

        JButton checkNowButton = new JButton("Verificar agora");
        checkNowButton.addActionListener(ev -> CnefeAutoUpdater.checkForUpdatesAsync(true));

        JPanel autoUpdateRow = new JPanel(new BorderLayout(5, 0));
        autoUpdateRow.add(autoUpdateBox, BorderLayout.CENTER);
        autoUpdateRow.add(checkNowButton, BorderLayout.EAST);

        JLabel autoUpdateInfo = new JLabel(
            "<html><body style='width: 420px;'>" +
            "Baixa o <b>.jar</b> atualizado quando houver mudança em relação à versão instalada. " +
            "Se o JOSM já estiver aberto, reinicie-o para carregar a nova versão." +
            "</body></html>"
        );
        autoUpdateInfo.setFont(autoUpdateInfo.getFont().deriveFont(Font.PLAIN, 11.5f));

        autoUpdatePanel.add(autoUpdateRow, BorderLayout.NORTH);
        autoUpdatePanel.add(autoUpdateInfo, BorderLayout.CENTER);

        // 7. Funcionalidade opcional de IBGE:COD_UNICO_ENDERECO duplicado
        JPanel ibgePanel = new JPanel(new BorderLayout(5, 6));
        ibgePanel.setBorder(createAlternatingSectionBorder(" IBGE:COD_UNICO_ENDERECO Duplicado ", sectionIdx++));

        JCheckBox checkIbgeBox = new JCheckBox(
            "Ativar verificação e resolução de IBGE:COD_UNICO_ENDERECO duplicado",
            checkDuplicateIbge
        );

        JLabel infoLabel = new JLabel(
            "<html><body style='width: 420px;'>" +
            "<b>Atenção:</b> Esta funcionalidade foi desativada por padrão por não se tratar de um problema real. " +
            "Mas que pode ser reativada se em algum momento a comunidade decidir que é um problema." +
            "</body></html>"
        );
        infoLabel.setFont(infoLabel.getFont().deriveFont(Font.PLAIN, 11.5f));

        ibgePanel.add(checkIbgeBox, BorderLayout.NORTH);
        ibgePanel.add(infoLabel, BorderLayout.CENTER);

        mainPanel.add(distancePanel);
        mainPanel.add(Box.createVerticalStrut(10));
        mainPanel.add(placesPanel);
        mainPanel.add(Box.createVerticalStrut(10));
        mainPanel.add(requireIbgePanel);
        mainPanel.add(Box.createVerticalStrut(10));
        mainPanel.add(toolbarPanel);
        mainPanel.add(Box.createVerticalStrut(10));
        mainPanel.add(mvtPanel);
        mainPanel.add(Box.createVerticalStrut(10));
        mainPanel.add(autoUpdatePanel);
        mainPanel.add(Box.createVerticalStrut(10));
        mainPanel.add(ibgePanel);

        JScrollPane scrollPane = new JScrollPane(mainPanel);
        scrollPane.setBorder(BorderFactory.createEmptyBorder(4, 4, 4, 4));
        scrollPane.getVerticalScrollBar().setUnitIncrement(16);
        scrollPane.getHorizontalScrollBar().setUnitIncrement(16);

        while (true) {
            AtomicInteger choice = new AtomicInteger(JOptionPane.CANCEL_OPTION);
            JDialog dialog = new JDialog(
                MainApplication.getMainFrame(),
                "CNEFE 2022 - Configurações",
                Dialog.ModalityType.APPLICATION_MODAL
            );

            JButton restoreButton = new JButton("Restaurar configurações iniciais");
            JButton okButton = new JButton("OK");
            JButton cancelButton = new JButton("Cancelar");

            restoreButton.addActionListener(ev -> {
                int confirm = JOptionPane.showConfirmDialog(
                    dialog,
                    "Deseja restaurar todas as configurações do CNEFE 2022 para os valores iniciais?",
                    "Restaurar configurações iniciais",
                    JOptionPane.YES_NO_OPTION,
                    JOptionPane.QUESTION_MESSAGE
                );
                if (confirm == JOptionPane.YES_OPTION) {
                    CnefePlugin.resetToDefaultSettings();
                    dialog.dispose();
                    JOptionPane.showMessageDialog(
                        MainApplication.getMainFrame(),
                        "Configurações iniciais restauradas.",
                        "CNEFE 2022",
                        JOptionPane.INFORMATION_MESSAGE
                    );
                }
            });

            okButton.addActionListener(ev -> {
                choice.set(JOptionPane.OK_OPTION);
                dialog.dispose();
            });
            cancelButton.addActionListener(ev -> {
                choice.set(JOptionPane.CANCEL_OPTION);
                dialog.dispose();
            });

            JPanel buttonPanel = new JPanel(new BorderLayout(8, 4));
            JPanel leftButtons = new JPanel(new FlowLayout(FlowLayout.LEFT, 4, 0));
            leftButtons.add(restoreButton);
            JPanel rightButtons = new JPanel(new FlowLayout(FlowLayout.RIGHT, 8, 0));
            rightButtons.add(okButton);
            rightButtons.add(cancelButton);
            buttonPanel.add(leftButtons, BorderLayout.WEST);
            buttonPanel.add(rightButtons, BorderLayout.EAST);

            JPanel root = new JPanel(new BorderLayout(4, 4));
            root.add(scrollPane, BorderLayout.CENTER);
            root.add(buttonPanel, BorderLayout.SOUTH);

            dialog.setContentPane(root);
            dialog.getRootPane().setDefaultButton(okButton);
            dialog.setMinimumSize(new Dimension(440, 280));
            dialog.setSize(new Dimension(560, 620));
            dialog.setResizable(true);
            dialog.setLocationRelativeTo(MainApplication.getMainFrame());
            dialog.setVisible(true);

            int result = choice.get();
            if (result != JOptionPane.OK_OPTION) {
                return;
            }

            String typedUrl = mvtUrlField.getText() != null ? mvtUrlField.getText().trim() : "";
            String normalizedUrl = CnefeImageryManager.normalizeMvtUrl(typedUrl);

            if (!normalizedUrl.isEmpty() && !CnefeImageryManager.isValidHttpUrl(normalizedUrl)) {
                JOptionPane.showMessageDialog(
                    MainApplication.getMainFrame(),
                    "Informe uma URL MVT válida começando com http:// ou https:// (ou deixe em branco para remover).",
                    "CNEFE - URL MVT Inválida",
                    JOptionPane.WARNING_MESSAGE
                );
                continue;
            }

            Set<String> selectedToolbarIds = new LinkedHashSet<>();
            for (Map.Entry<String, JCheckBox> entry : toolbarCheckboxes.entrySet()) {
                if (entry.getValue().isSelected()) {
                    selectedToolbarIds.add(entry.getKey());
                }
            }

            Config.getPref().putDouble(PREF_DISTANCE, slider.getValue());
            Config.getPref().putDouble(PREF_PLACE_FAR_METERS, ((Number) farSpinner.getValue()).doubleValue());
            Config.getPref().putBoolean(PREF_PLACE_LIVE, liveBox.isSelected());
            Config.getPref().putBoolean(PREF_REQUIRE_IBGE_ON_102_103, requireIbgeBox.isSelected());
            Config.getPref().putBoolean(CnefeMvtTokenSync.PREF_MVT_AUTO_SYNC, autoSyncMvtBox.isSelected());
            Config.getPref().putBoolean(CnefeAutoUpdater.PREF_AUTO_UPDATE, autoUpdateBox.isSelected());
            Config.getPref().putBoolean(PREF_CHECK_DUPLICATE_IBGE, checkIbgeBox.isSelected());
            CnefePlugin.setEnabledToolbarActionIds(selectedToolbarIds);

            try {
                CnefeImageryManager.syncImageryEntry(normalizedUrl, currentMvtUrl);
                Config.getPref().put(PREF_MVT_URL, normalizedUrl);

                if (!normalizedUrl.isEmpty()) {
                    CnefeImageryManager.notifyImageryUpdated(
                        "Camada <b>" + CnefeImageryManager.LAYER_NAME + "</b> atualizada nas imagens do JOSM."
                    );
                } else if (!currentMvtUrl.isEmpty()) {
                    CnefeImageryManager.notifyImageryUpdated(
                        "Camada <b>" + CnefeImageryManager.LAYER_NAME + "</b> removida das imagens do JOSM."
                    );
                }
            } catch (Exception ex) {
                JOptionPane.showMessageDialog(
                    MainApplication.getMainFrame(),
                    "Não foi possível atualizar a camada de imagem no JOSM: " + ex.getMessage(),
                    "CNEFE - Erro na Camada MVT",
                    JOptionPane.ERROR_MESSAGE
                );
                continue;
            }

            if (autoSyncMvtBox.isSelected() && normalizedUrl.isEmpty()) {
                CnefeMvtTokenSync.syncAsync(false);
            }

            CnefeSplitAction.getInstance().refreshEnabledState();
            CnefeConflictPanel.getInstance().refreshState();
            CnefePlaceLiveMonitor.getInstance().syncLayers();
            return;
        }
    }
}
