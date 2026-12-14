package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.spi.preferences.Config;

import javax.swing.*;
import java.awt.*;
import java.awt.event.ActionEvent;

public class CnefeConfigAction extends JosmAction {
    private static final CnefeConfigAction INSTANCE = new CnefeConfigAction();

    public static final String PREF_DISTANCE = "plugins.cnefe.distance.threshold";
    public static final String PREF_CHECK_DUPLICATE_IBGE = "plugins.cnefe.check.duplicate.ibge";
    public static final String PREF_REQUIRE_IBGE_ON_102_103 = "plugins.cnefe.require.ibge.102.103";

    public static final String PREF_PLACE_FAR_METERS = "plugins.cnefe.places.far_meters";
    public static final String PREF_PLACE_LIVE = "plugins.cnefe.places.live";
    public static final String PREF_MVT_URL = "plugins.cnefe.mvt.url";

    private CnefeConfigAction() {
        super(
            "Configurações do CNEFE 2022...",
            null,
            "Configura opções do plugin e do Validador CNEFE 2022",
            null,
            false
        );
    }

    public static CnefeConfigAction getInstance() {
        return INSTANCE;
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

        JPanel mainPanel = new JPanel();
        mainPanel.setLayout(new BoxLayout(mainPanel, BoxLayout.Y_AXIS));
        mainPanel.setBorder(BorderFactory.createEmptyBorder(6, 6, 6, 6));

        // 1. Distância de proximidade (POIs / endereços)
        JPanel distancePanel = new JPanel(new BorderLayout(5, 5));
        distancePanel.setBorder(BorderFactory.createTitledBorder(" Distância de Proximidade - Validação de POIs "));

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
        placesPanel.setBorder(BorderFactory.createTitledBorder(" Possíveis Nomes de lugares duplicados "));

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
        requireIbgePanel.setBorder(BorderFactory.createTitledBorder(" Regras de Nomes Similares e Tags Comuns (102 e 103) "));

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

        // 4. Camada MVT nas Imagens do JOSM
        JPanel mvtPanel = new JPanel();
        mvtPanel.setLayout(new BoxLayout(mvtPanel, BoxLayout.Y_AXIS));
        mvtPanel.setBorder(BorderFactory.createTitledBorder(" Camada MVT nas Imagens do JOSM "));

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

        // 5. Atualização Automática do Plugin
        JPanel autoUpdatePanel = new JPanel(new BorderLayout(5, 4));
        autoUpdatePanel.setBorder(BorderFactory.createTitledBorder(" Atualização Automática do Plugin "));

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

        // 6. Funcionalidade opcional de IBGE:COD_UNICO_ENDERECO duplicado
        JPanel ibgePanel = new JPanel(new BorderLayout(5, 6));
        ibgePanel.setBorder(BorderFactory.createTitledBorder(" IBGE:COD_UNICO_ENDERECO Duplicado "));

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
        mainPanel.add(Box.createVerticalStrut(8));
        mainPanel.add(placesPanel);
        mainPanel.add(Box.createVerticalStrut(8));
        mainPanel.add(requireIbgePanel);
        mainPanel.add(Box.createVerticalStrut(8));
        mainPanel.add(mvtPanel);
        mainPanel.add(Box.createVerticalStrut(8));
        mainPanel.add(autoUpdatePanel);
        mainPanel.add(Box.createVerticalStrut(8));
        mainPanel.add(ibgePanel);

        while (true) {
            int result = JOptionPane.showConfirmDialog(
                MainApplication.getMainFrame(),
                mainPanel,
                "CNEFE 2022 - Configurações",
                JOptionPane.OK_CANCEL_OPTION,
                JOptionPane.PLAIN_MESSAGE
            );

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

            Config.getPref().putDouble(PREF_DISTANCE, slider.getValue());
            Config.getPref().putDouble(PREF_PLACE_FAR_METERS, ((Number) farSpinner.getValue()).doubleValue());
            Config.getPref().putBoolean(PREF_PLACE_LIVE, liveBox.isSelected());
            Config.getPref().putBoolean(PREF_REQUIRE_IBGE_ON_102_103, requireIbgeBox.isSelected());
            Config.getPref().putBoolean(CnefeMvtTokenSync.PREF_MVT_AUTO_SYNC, autoSyncMvtBox.isSelected());
            Config.getPref().putBoolean(CnefeAutoUpdater.PREF_AUTO_UPDATE, autoUpdateBox.isSelected());
            Config.getPref().putBoolean(PREF_CHECK_DUPLICATE_IBGE, checkIbgeBox.isSelected());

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
