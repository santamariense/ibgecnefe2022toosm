package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.gui.MainApplication;

import javax.swing.JLabel;
import javax.swing.JOptionPane;
import javax.swing.border.EmptyBorder;
import java.awt.event.ActionEvent;

public class CnefeAboutAction extends JosmAction {
    private static final CnefeAboutAction INSTANCE = new CnefeAboutAction();

    private CnefeAboutAction() {
        super("Sobre o CNEFE 2022", null, "Exibe informações sobre o plugin CNEFE 2022", null, false);
    }

    public static CnefeAboutAction getInstance() {
        return INSTANCE;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        JLabel label = new JLabel(
            "<html><body style='width: 410px; font-family: sans-serif; line-height: 1.4;'>" +
            "<h2 style='margin: 0 0 6px 0;'>CNEFE 2022 para OpenStreetMap - JOSM</h2>" +
            "<p style='margin: 0 0 10px 0;'>" +
            "Ferramenta de auxílio ao mapeamento, à validação e à resolução de conflitos " +
            "com dados provenientes do CNEFE 2022 / IBGE." +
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
            "<p style='margin: 0; font-size: 11px; color: #555555;'>" +
            "<i>Aviso:</i> Esta ferramenta não foi criada nem mantida pelo IBGE, " +
            "e os dados utilizados são adaptados para o fluxo de edição no OSM." +
            "</p>" +
            "</body></html>"
        );
        label.setBorder(new EmptyBorder(6, 6, 6, 6));

        JOptionPane.showMessageDialog(
            MainApplication.getMainFrame(),
            label,
            "Sobre o CNEFE 2022",
            JOptionPane.INFORMATION_MESSAGE
        );
    }
}
