package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.gui.MainApplication;

import javax.swing.JButton;
import javax.swing.JDialog;
import javax.swing.JEditorPane;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.border.EmptyBorder;
import javax.swing.event.HyperlinkEvent;
import java.awt.BorderLayout;
import java.awt.Desktop;
import java.awt.Dimension;
import java.awt.FlowLayout;
import java.awt.event.ActionEvent;

public class CnefeAboutAction extends JosmAction {
    private static final CnefeAboutAction INSTANCE = new CnefeAboutAction();

    private static final String ISSUES_URL =
        "https://github.com/santamariense/ibgecnefe2022toosm/issues/new?labels=josm%20plugin%20cnefe";

    private CnefeAboutAction() {
        super(
            "Sobre o plugin CNEFE 2022 para OpenStreetMap",
            null,
            "Exibe informações sobre o plugin CNEFE 2022 para OpenStreetMap",
            null,
            false
        );
    }

    public static CnefeAboutAction getInstance() {
        return INSTANCE;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        JEditorPane pane = new JEditorPane(
            "text/html",
            "<html><body style='font-family: sans-serif; line-height: 1.4; margin: 4px;'>" +
            "<h2 style='margin: 0 0 6px 0;'>CNEFE 2022 para OpenStreetMap - JOSM</h2>" +
            "<p style='margin: 0 0 10px 0;'>" +
            "Ferramenta de auxílio ao mapeamento, à validação e à resolução de conflitos " +
            "no OpenStreetMap. <b>Os dados acessíveis pelo plugin são derivados dos dados do CNEFE 2022</b> " +
            "(Cadastro Nacional de Endereços para Fins Estatísticos / IBGE)." +
            "</p>" +
            "<p style='margin: 0 0 10px 0;'>" +
            "<b>Desenvolvimento:</b> santamariense<br>" +
            "<b>Versão:</b> 1.0.0" +
            "</p>" +
            "<p style='margin: 0 0 4px 0;'><b>Créditos e referências:</b></p>" +
            "<ul style='margin: 2px 0 10px 18px; padding: 0;'>" +
            "<li>Detecção de nomes similares de lugares/bairros inspirada no plugin " +
            "<b>bairrodup.jar</b>, de <b>raphaelmirc</b>.</li>" +
            "</ul>" +
            "<p style='margin: 0 0 10px 0;'>" +
            "<b>Problemas e sugestões:</b> relatar em<br>" +
            "<a href='" + ISSUES_URL + "'>" + ISSUES_URL + "</a>" +
            "</p>" +
            "<p style='margin: 0; font-size: 11px; color: #555555;'>" +
            "<i>Aviso:</i> Esta ferramenta não foi criada nem mantida pelo IBGE, " +
            "e os dados utilizados são derivados e adaptados para o fluxo de edição no OSM." +
            "</p>" +
            "</body></html>"
        );
        pane.setEditable(false);
        pane.setOpaque(true);
        pane.setBorder(new EmptyBorder(8, 10, 8, 10));
        pane.addHyperlinkListener(ev -> {
            if (ev.getEventType() == HyperlinkEvent.EventType.ACTIVATED && ev.getURL() != null) {
                try {
                    if (Desktop.isDesktopSupported() && Desktop.getDesktop().isSupported(Desktop.Action.BROWSE)) {
                        Desktop.getDesktop().browse(ev.getURL().toURI());
                    } else {
                        new ProcessBuilder("xdg-open", ev.getURL().toString()).start();
                    }
                } catch (Exception ignored) {
                }
            }
        });

        JScrollPane scrollPane = new JScrollPane(pane);
        scrollPane.setBorder(new EmptyBorder(4, 4, 4, 4));
        scrollPane.getVerticalScrollBar().setUnitIncrement(16);
        scrollPane.getHorizontalScrollBar().setUnitIncrement(16);

        JButton closeButton = new JButton("Fechar");
        JDialog dialog = new JDialog(MainApplication.getMainFrame(), "Sobre o plugin CNEFE 2022 para OpenStreetMap", true);
        closeButton.addActionListener(ev -> dialog.dispose());

        JPanel footer = new JPanel(new FlowLayout(FlowLayout.RIGHT));
        footer.add(closeButton);

        JPanel root = new JPanel(new BorderLayout(6, 6));
        root.setBorder(new EmptyBorder(6, 6, 6, 6));
        root.add(scrollPane, BorderLayout.CENTER);
        root.add(footer, BorderLayout.SOUTH);

        dialog.setContentPane(root);
        dialog.setMinimumSize(new Dimension(340, 220));
        dialog.setSize(new Dimension(480, 360));
        dialog.setResizable(true);
        dialog.setLocationRelativeTo(MainApplication.getMainFrame());
        dialog.setVisible(true);
    }
}
