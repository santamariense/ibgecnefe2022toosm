package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.PleaseWaitRunnable;
import org.openstreetmap.josm.gui.layer.OsmDataLayer;
import org.openstreetmap.josm.gui.progress.NullProgressMonitor;
import org.openstreetmap.josm.io.OsmReader;
import org.openstreetmap.josm.io.OsmTransferException;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.HttpClient;
import org.openstreetmap.josm.tools.Logging;

import javax.swing.BorderFactory;
import javax.swing.JButton;
import javax.swing.JCheckBox;
import javax.swing.JComboBox;
import javax.swing.JDialog;
import javax.swing.JLabel;
import javax.swing.JOptionPane;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.JSpinner;
import javax.swing.JTextArea;
import javax.swing.JTextField;
import javax.swing.SpinnerNumberModel;
import javax.swing.SwingUtilities;
import javax.swing.event.DocumentEvent;
import javax.swing.event.DocumentListener;
import java.awt.BorderLayout;
import java.awt.Dimension;
import java.awt.FlowLayout;
import java.awt.Font;
import java.awt.GridBagConstraints;
import java.awt.GridBagLayout;
import java.awt.Insets;
import java.awt.event.ActionEvent;
import java.io.IOException;
import java.io.InputStream;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Set;

public class CnefeOverpassDownloadAction extends JosmAction {

    private static final CnefeOverpassDownloadAction INSTANCE = new CnefeOverpassDownloadAction();

    private static final String PREF_MUNICIPIO = "cnefe.overpass.municipio";
    private static final String PREF_ESTADO_IDX = "cnefe.overpass.estado.index";
    private static final String PREF_SERVER_URL = "cnefe.overpass.server.url";
    private static final String PREF_TIMEOUT = "cnefe.overpass.timeout";
    private static final String PREF_CHK_PLACE = "cnefe.overpass.chk.place";
    private static final String PREF_CHK_HIGHWAY = "cnefe.overpass.chk.highway";
    private static final String PREF_CHK_CNEFE = "cnefe.overpass.chk.cnefe";
    private static final String PREF_MERGE_ACTIVE = "cnefe.overpass.merge.active";

    private static final String[] SERVIDORES_OVERPASS = new String[] {
        "FOSSGIS (Principal) - https://overpass-api.de/api/interpreter",
        "Private.coffee - https://overpass.private.coffee/api/interpreter",
        "VK Maps - https://maps.vk.com/osm/tools/overpass/api/interpreter"
    };

    private static final String[] ESTADOS_BR = new String[] {
        "AC - Acre",
        "AL - Alagoas",
        "AP - Amapa",
        "AM - Amazonas",
        "BA - Bahia",
        "CE - Ceara",
        "DF - Distrito Federal",
        "ES - Espirito Santo",
        "GO - Goias",
        "MA - Maranhao",
        "MT - Mato Grosso",
        "MS - Mato Grosso do Sul",
        "MG - Minas Gerais",
        "PA - Para",
        "PB - Paraiba",
        "PR - Parana",
        "PE - Pernambuco",
        "PI - Piaui",
        "RJ - Rio de Janeiro",
        "RN - Rio Grande do Norte",
        "RS - Rio Grande do Sul",
        "RO - Rondonia",
        "RR - Roraima",
        "SC - Santa Catarina",
        "SP - Sao Paulo",
        "SE - Sergipe",
        "TO - Tocantins"
    };

    private CnefeOverpassDownloadAction() {
        super(
            "Baixar dados do Overpass...",
            "download_city",
            "Baixa nos place=*, vias highway=* e objetos com IBGE:COD_UNICO_ENDERECO por municipio e estado",
            null,
            false
        );
    }

    public static CnefeOverpassDownloadAction getInstance() {
        return INSTANCE;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        JDialog dialog = new JDialog(
            MainApplication.getMainFrame(),
            "CNEFE 2022 - Baixar Cidade do Overpass (vias, bairros, endereços, POIs)",
            true
        );
        dialog.setLayout(new BorderLayout(8, 8));

        JPanel mainPanel = new JPanel(new BorderLayout(8, 8));
        mainPanel.setBorder(BorderFactory.createEmptyBorder(10, 12, 10, 12));

        JPanel formPanel = new JPanel(new GridBagLayout());
        GridBagConstraints gbc = new GridBagConstraints();
        gbc.insets = new Insets(4, 4, 4, 4);
        gbc.anchor = GridBagConstraints.WEST;
        gbc.fill = GridBagConstraints.HORIZONTAL;

        JTextField txtMunicipio = new JTextField(Config.getPref().get(PREF_MUNICIPIO, "Gramado"), 24);
        JComboBox<String> cmbEstado = new JComboBox<>(ESTADOS_BR);
        int savedIdx = Config.getPref().getInt(PREF_ESTADO_IDX, 20);
        if (savedIdx >= 0 && savedIdx < ESTADOS_BR.length) {
            cmbEstado.setSelectedIndex(savedIdx);
        }

        List<String> serverOptions = buildServerOptionsFromJosm();
        JComboBox<String> cmbServidor = new JComboBox<>(serverOptions.toArray(new String[0]));
        cmbServidor.setEditable(true);
        String savedServer = Config.getPref().get(PREF_SERVER_URL, serverOptions.get(0));
        if (savedServer != null && !savedServer.isBlank()) {
            cmbServidor.setSelectedItem(savedServer);
        }

        int savedTimeout = Config.getPref().getInt(PREF_TIMEOUT, 180);
        JSpinner spnTimeout = new JSpinner(new SpinnerNumberModel(savedTimeout, 30, 900, 30));

        gbc.gridx = 0;
        gbc.gridy = 0;
        gbc.weightx = 0;
        formPanel.add(new JLabel("Municipio:"), gbc);
        gbc.gridx = 1;
        gbc.gridy = 0;
        gbc.weightx = 1.0;
        formPanel.add(txtMunicipio, gbc);

        gbc.gridx = 0;
        gbc.gridy = 1;
        gbc.weightx = 0;
        formPanel.add(new JLabel("Estado:"), gbc);
        gbc.gridx = 1;
        gbc.gridy = 1;
        gbc.weightx = 1.0;
        formPanel.add(cmbEstado, gbc);

        gbc.gridx = 0;
        gbc.gridy = 2;
        gbc.weightx = 0;
        formPanel.add(new JLabel("Servidor Overpass:"), gbc);
        gbc.gridx = 1;
        gbc.gridy = 2;
        gbc.weightx = 1.0;
        formPanel.add(cmbServidor, gbc);

        gbc.gridx = 0;
        gbc.gridy = 3;
        gbc.weightx = 0;
        formPanel.add(new JLabel("Timeout (segundos):"), gbc);
        gbc.gridx = 1;
        gbc.gridy = 3;
        gbc.weightx = 0;
        formPanel.add(spnTimeout, gbc);

        JPanel checksPanel = new JPanel(new GridBagLayout());
        checksPanel.setBorder(BorderFactory.createTitledBorder("Camadas / filtros para baixar"));
        GridBagConstraints cg = new GridBagConstraints();
        cg.insets = new Insets(2, 6, 2, 6);
        cg.anchor = GridBagConstraints.WEST;
        cg.fill = GridBagConstraints.HORIZONTAL;
        cg.weightx = 1.0;

        JCheckBox chkPlace = new JCheckBox("type:node place=* (Pontos de lugares)", Config.getPref().getBoolean(PREF_CHK_PLACE, true));
        JCheckBox chkHighway = new JCheckBox("type:way highway=* (vias terrestres)", Config.getPref().getBoolean(PREF_CHK_HIGHWAY, true));
        JCheckBox chkCnefe = new JCheckBox("IBGE:COD_UNICO_ENDERECO=* (Endereços/POIs do CNEFE 2022)", Config.getPref().getBoolean(PREF_CHK_CNEFE, true));
        JCheckBox chkMerge = new JCheckBox(
            "Mesclar na camada de dados ativa (se existir)",
            Config.getPref().getBoolean(PREF_MERGE_ACTIVE, true)
        );

        cg.gridx = 0;
        cg.gridy = 0;
        checksPanel.add(chkPlace, cg);
        cg.gridx = 0;
        cg.gridy = 1;
        checksPanel.add(chkHighway, cg);
        cg.gridx = 0;
        cg.gridy = 2;
        checksPanel.add(chkCnefe, cg);
        cg.gridx = 0;
        cg.gridy = 3;
        checksPanel.add(chkMerge, cg);

        JPanel topWrapper = new JPanel(new BorderLayout(6, 6));
        topWrapper.add(formPanel, BorderLayout.NORTH);
        topWrapper.add(checksPanel, BorderLayout.CENTER);

        JTextArea txtQuery = new JTextArea(13, 60);
        txtQuery.setFont(new Font(Font.MONOSPACED, Font.PLAIN, 12));
        txtQuery.setLineWrap(false);

        JPanel queryPanel = new JPanel(new BorderLayout(4, 4));
        queryPanel.setBorder(BorderFactory.createTitledBorder("Consulta Overpass QL (atualizada automaticamente - editavel)"));
        queryPanel.add(new JScrollPane(txtQuery), BorderLayout.CENTER);

        Runnable rebuildQuery = () -> {
            String municipio = txtMunicipio.getText().trim();
            String estadoSel = String.valueOf(cmbEstado.getSelectedItem());
            String uf = estadoSel.length() >= 2 ? estadoSel.substring(0, 2) : "RS";
            int timeout = ((Number) spnTimeout.getValue()).intValue();
            txtQuery.setText(buildOverpassQuery(
                municipio,
                uf,
                timeout,
                chkPlace.isSelected(),
                chkHighway.isSelected(),
                chkCnefe.isSelected()
            ));
            txtQuery.setCaretPosition(0);
        };

        txtMunicipio.getDocument().addDocumentListener(new DocumentListener() {
            @Override
            public void insertUpdate(DocumentEvent ev) {
                rebuildQuery.run();
            }

            @Override
            public void removeUpdate(DocumentEvent ev) {
                rebuildQuery.run();
            }

            @Override
            public void changedUpdate(DocumentEvent ev) {
                rebuildQuery.run();
            }
        });
        cmbEstado.addActionListener(ev -> rebuildQuery.run());
        spnTimeout.addChangeListener(ev -> rebuildQuery.run());
        chkPlace.addActionListener(ev -> rebuildQuery.run());
        chkHighway.addActionListener(ev -> rebuildQuery.run());
        chkCnefe.addActionListener(ev -> rebuildQuery.run());

        rebuildQuery.run();

        JPanel btnPanel = new JPanel(new FlowLayout(FlowLayout.RIGHT, 8, 6));
        JButton btnRegenerate = new JButton("Restaurar consulta");
        JButton btnCancel = new JButton("Cancelar");
        JButton btnDownload = new JButton("Baixar do Overpass");

        btnRegenerate.addActionListener(ev -> rebuildQuery.run());
        btnCancel.addActionListener(ev -> dialog.dispose());

        btnDownload.addActionListener(ev -> {
            String municipio = txtMunicipio.getText().trim();
            String queryText = txtQuery.getText().trim();
            Object rawServerObj = cmbServidor.getEditor().getItem();
            String rawServer = rawServerObj != null ? rawServerObj.toString().trim() : "";
            String serverUrl = extractAndNormalizeUrl(rawServer);

            if (municipio.isEmpty()) {
                JOptionPane.showMessageDialog(
                    dialog,
                    "Informe o nome do municipio.",
                    "Campo obrigatorio",
                    JOptionPane.WARNING_MESSAGE
                );
                txtMunicipio.requestFocusInWindow();
                return;
            }
            if (serverUrl.isEmpty()) {
                JOptionPane.showMessageDialog(
                    dialog,
                    "Informe ou selecione uma URL valida de servidor Overpass.",
                    "Servidor invalido",
                    JOptionPane.WARNING_MESSAGE
                );
                cmbServidor.requestFocusInWindow();
                return;
            }
            if (!chkPlace.isSelected() && !chkHighway.isSelected() && !chkCnefe.isSelected() && queryText.isEmpty()) {
                JOptionPane.showMessageDialog(
                    dialog,
                    "Selecione ao menos uma caixa de filtro ou informe uma consulta Overpass QL.",
                    "Nenhum filtro selecionado",
                    JOptionPane.WARNING_MESSAGE
                );
                return;
            }

            String estadoSel = String.valueOf(cmbEstado.getSelectedItem());
            String uf = estadoSel.length() >= 2 ? estadoSel.substring(0, 2) : "RS";
            int timeout = ((Number) spnTimeout.getValue()).intValue();
            boolean mergeActive = chkMerge.isSelected();

            Config.getPref().put(PREF_MUNICIPIO, municipio);
            Config.getPref().putInt(PREF_ESTADO_IDX, cmbEstado.getSelectedIndex());
            Config.getPref().put(PREF_SERVER_URL, rawServer);
            Config.getPref().putInt(PREF_TIMEOUT, timeout);
            Config.getPref().putBoolean(PREF_CHK_PLACE, chkPlace.isSelected());
            Config.getPref().putBoolean(PREF_CHK_HIGHWAY, chkHighway.isSelected());
            Config.getPref().putBoolean(PREF_CHK_CNEFE, chkCnefe.isSelected());
            Config.getPref().putBoolean(PREF_MERGE_ACTIVE, mergeActive);

            dialog.dispose();
            String layerTitle = "Overpass - " + municipio + "/" + uf;
            MainApplication.worker.submit(
                new OverpassDownloadTask(layerTitle, serverUrl, queryText, timeout, mergeActive)
            );
        });

        btnPanel.add(btnRegenerate);
        btnPanel.add(btnCancel);
        btnPanel.add(btnDownload);

        mainPanel.add(topWrapper, BorderLayout.NORTH);
        mainPanel.add(queryPanel, BorderLayout.CENTER);
        mainPanel.add(btnPanel, BorderLayout.SOUTH);

        dialog.setContentPane(mainPanel);
        dialog.getRootPane().setDefaultButton(btnDownload);
        dialog.pack();
        dialog.setLocationRelativeTo(MainApplication.getMainFrame());
        dialog.setVisible(true);
    }

    private static List<String> buildServerOptionsFromJosm() {
        List<String> options = new ArrayList<>();
        for (String srv : SERVIDORES_OVERPASS) {
            options.add(srv);
        }

        try {
            List<String> josmServers = Config.getPref().getList("download.overpass.servers", Collections.emptyList());
            if (josmServers != null) {
                for (String item : josmServers) {
                    collectUrlsFromValue(item, "download.overpass.servers", options);
                }
            }

            Set<String> keys = Config.getPref().getKeySet();
            if (keys != null) {
                for (String key : keys) {
                    if (key == null) {
                        continue;
                    }
                    String lower = key.toLowerCase();
                    if (lower.startsWith("cnefe.overpass.") || !lower.contains("overpass")) {
                        continue;
                    }
                    String strVal = Config.getPref().get(key, "");
                    if (strVal != null && !strVal.isBlank()) {
                        for (String part : strVal.split("[,;\\n]")) {
                            collectUrlsFromValue(part.trim(), key, options);
                        }
                    }
                    List<String> listVal = Config.getPref().getList(key, Collections.emptyList());
                    if (listVal != null) {
                        for (String item : listVal) {
                            collectUrlsFromValue(item, key, options);
                        }
                    }
                }
            }
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao carregar servidores overpass do JOSM: " + t.getMessage());
        }

        return options;
    }

    private static void collectUrlsFromValue(Object val, String sourceKey, List<String> options) {
        if (val == null) {
            return;
        }
        if (val instanceof String) {
            String normalized = extractAndNormalizeUrl((String) val);
            if (!normalized.isEmpty() && !containsUrl(options, normalized)) {
                options.add("JOSM (" + sourceKey + ") - " + normalized);
            }
            return;
        }
        if (val instanceof Collection<?>) {
            for (Object item : (Collection<?>) val) {
                collectUrlsFromValue(item, sourceKey, options);
            }
            return;
        }
        if (val instanceof Map<?, ?>) {
            for (Object item : ((Map<?, ?>) val).values()) {
                collectUrlsFromValue(item, sourceKey, options);
            }
            return;
        }
        String asStr = val.toString();
        String normalized = extractAndNormalizeUrl(asStr);
        if (!normalized.isEmpty() && !containsUrl(options, normalized)) {
            options.add("JOSM (" + sourceKey + ") - " + normalized);
        }
    }

    private static boolean containsUrl(List<String> options, String url) {
        for (String opt : options) {
            if (opt.contains(url)) {
                return true;
            }
        }
        return false;
    }

    private static String extractAndNormalizeUrl(String raw) {
        if (raw == null || raw.isBlank()) {
            return "";
        }
        String candidate = raw.trim();
        int httpIdx = candidate.indexOf("http://");
        int httpsIdx = candidate.indexOf("https://");
        int idx = -1;
        if (httpIdx >= 0 && httpsIdx >= 0) {
            idx = Math.min(httpIdx, httpsIdx);
        } else if (httpIdx >= 0) {
            idx = httpIdx;
        } else if (httpsIdx >= 0) {
            idx = httpsIdx;
        }
        if (idx >= 0) {
            candidate = candidate.substring(idx).trim();
        }
        int spaceIdx = candidate.indexOf(' ');
        if (spaceIdx > 0) {
            candidate = candidate.substring(0, spaceIdx).trim();
        }
        candidate = candidate.replace(")", "").replace("(", "").replace("]", "").replace("[", "").trim();
        return normalizeInterpreterUrl(candidate);
    }

    private static String normalizeInterpreterUrl(String url) {
        if (url == null || url.isBlank()) {
            return "";
        }
        String clean = url.trim();
        if (!clean.startsWith("http://") && !clean.startsWith("https://")) {
            return "";
        }
        if (!clean.contains("interpreter") && !clean.contains("?")) {
            while (clean.endsWith("/")) {
                clean = clean.substring(0, clean.length() - 1);
            }
            clean = clean + "/interpreter";
        }
        return clean;
    }

    private static String buildOverpassQuery(
            String municipio,
            String uf,
            int timeoutSec,
            boolean includePlace,
            boolean includeHighway,
            boolean includeCnefe) {

        String safeMun = escapeRegex(municipio.isEmpty() ? "Nome do Municipio" : municipio);
        String safeUf = uf.replace("\"", "");

        StringBuilder sb = new StringBuilder();
        sb.append("[out:xml][timeout:").append(timeoutSec).append("];\n");
        sb.append("area[\"boundary\"=\"administrative\"][\"admin_level\"=\"4\"][\"ISO3166-2\"=\"BR-")
          .append(safeUf).append("\"]->.estado;\n");
        sb.append("area[\"boundary\"=\"administrative\"][\"admin_level\"=\"8\"][\"name\"~\"^")
          .append(safeMun).append("$\",i](area.estado)->.municipio;\n");
        sb.append("(\n");
        sb.append("  rel[\"boundary\"=\"administrative\"][\"admin_level\"=\"8\"][\"name\"~\"^")
          .append(safeMun).append("$\",i](area.estado);\n");
        if (includePlace) {
            sb.append("  node[\"place\"](area.municipio);\n");
        }
        if (includeHighway) {
            sb.append("  way[\"highway\"](area.municipio);\n");
        }
        if (includeCnefe) {
            sb.append("  nwr[\"IBGE:COD_UNICO_ENDERECO\"](area.municipio);\n");
        }
        sb.append(");\n");
        sb.append("(._;>;);\n");
        sb.append("out meta;");
        return sb.toString();
    }

    private static String escapeRegex(String value) {
        StringBuilder out = new StringBuilder();
        String specials = "\\.^$|?*+()[]{}";
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            if (c == '"') {
                out.append("\\\"");
            } else if (specials.indexOf(c) >= 0) {
                out.append('\\').append(c);
            } else {
                out.append(c);
            }
        }
        return out.toString();
    }

    private static final class OverpassDownloadTask extends PleaseWaitRunnable {

        private final String layerTitle;
        private final String serverUrl;
        private final String query;
        private final int timeoutSec;
        private final boolean mergeActive;

        private volatile boolean canceled;
        private volatile HttpClient activeClient;
        private DataSet downloadedDataSet;
        private Exception error;

        OverpassDownloadTask(String layerTitle, String serverUrl, String query, int timeoutSec, boolean mergeActive) {
            super("Baixando dados do Overpass (" + layerTitle + ")");
            this.layerTitle = layerTitle;
            this.serverUrl = serverUrl;
            this.query = query;
            this.timeoutSec = timeoutSec;
            this.mergeActive = mergeActive;
        }

        @Override
        protected void cancel() {
            canceled = true;
            HttpClient c = activeClient;
            if (c != null) {
                try {
                    c.disconnect();
                } catch (Throwable ignored) {
                }
            }
        }

        @Override
        protected void realRun() throws IOException, OsmTransferException {
            getProgressMonitor().indeterminateSubTask("Consultando " + serverUrl + " (" + timeoutSec + "s timeout)...");

            try {
                String targetUrl = normalizeInterpreterUrl(serverUrl);
                if (targetUrl.isEmpty()) {
                    throw new IOException("URL do servidor Overpass invalida: " + serverUrl);
                }

                String body = "data=" + URLEncoder.encode(query, StandardCharsets.UTF_8);

                HttpClient client = HttpClient.create(new URL(targetUrl), "POST")
                    .setAccept("*/*")
                    .setHeader("Content-Type", "application/x-www-form-urlencoded; charset=UTF-8")
                    .setConnectTimeout(30_000)
                    .setReadTimeout((timeoutSec + 30) * 1000)
                    .setRequestBody(body.getBytes(StandardCharsets.UTF_8))
                    .setReasonForRequest("CNEFE Overpass download");
                activeClient = client;

                HttpClient.Response response = client.connect(NullProgressMonitor.INSTANCE);
                try {
                    if (canceled) {
                        return;
                    }

                    int status = response.getResponseCode();
                    if (status != 200) {
                        String errBody = "";
                        try {
                            errBody = response.fetchContent();
                        } catch (Throwable ignored) {
                        }
                        throw new IOException(
                            "Servidor " + targetUrl + " retornou HTTP " + status
                                + (errBody.isEmpty() ? "" : ": " + errBody)
                        );
                    }

                    getProgressMonitor().indeterminateSubTask("Processando dados OSM recebidos...");
                    try (InputStream in = response.getContent()) {
                        downloadedDataSet = OsmReader.parseDataSet(in, NullProgressMonitor.INSTANCE);
                    }
                } finally {
                    response.disconnect();
                }
            } catch (Exception ex) {
                if (!canceled) {
                    error = ex;
                    Logging.warn("CNEFE 2022: erro ao baixar do Overpass: " + ex.getMessage());
                }
            } finally {
                activeClient = null;
            }
        }

        @Override
        protected void finish() {
            if (canceled) {
                return;
            }
            if (error != null) {
                String details = "Falha ao baixar dados do Overpass (" + serverUrl + "):\n\n"
                    + (error.getMessage() != null ? error.getMessage() : error.toString());

                JTextArea area = new JTextArea(details);
                area.setEditable(false);
                area.setLineWrap(true);
                area.setWrapStyleWord(true);
                area.setBackground(MainApplication.getMainFrame().getBackground());
                area.setCaretPosition(0);

                JScrollPane scroll = new JScrollPane(area);
                scroll.setPreferredSize(new Dimension(560, 220));

                JOptionPane.showMessageDialog(
                    MainApplication.getMainFrame(),
                    scroll,
                    "CNEFE 2022 - Erro no Overpass",
                    JOptionPane.ERROR_MESSAGE
                );
                return;
            }
            if (downloadedDataSet == null || downloadedDataSet.allPrimitives().isEmpty()) {
                JOptionPane.showMessageDialog(
                    MainApplication.getMainFrame(),
                    "Nenhum dado encontrado no Overpass para os criterios informados.\n" +
                    "Verifique a grafia do municipio ou o estado selecionado.",
                    "CNEFE 2022 - Overpass",
                    JOptionPane.INFORMATION_MESSAGE
                );
                return;
            }

            SwingUtilities.invokeLater(() -> {
                OsmDataLayer activeLayer = MainApplication.getLayerManager().getEditLayer();
                if (mergeActive && activeLayer != null) {
                    activeLayer.mergeFrom(downloadedDataSet);
                    activeLayer.onPostDownloadFromServer();
                } else {
                    OsmDataLayer newLayer = new OsmDataLayer(downloadedDataSet, layerTitle, null);
                    MainApplication.getLayerManager().addLayer(newLayer);
                    newLayer.onPostDownloadFromServer();
                }
            });
        }
    }
}
