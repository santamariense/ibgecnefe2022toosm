package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.tools.Shortcut;

import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;
import java.util.Collection;
import java.util.HashSet;
import java.util.Set;

public class CnefePostalCodeOrganizerAction extends JosmAction {

    private static final CnefePostalCodeOrganizerAction INSTANCE = new CnefePostalCodeOrganizerAction();

    private CnefePostalCodeOrganizerAction() {
        super(
            "Organizador de múltiplos CEPs por via",
            "ceps",
            "Organiza múltiplos CEPs por via (postal_code, side:even/odd, left/right) e suas respectivas tags source:*",
            Shortcut.registerShortcut(
                "cnefe:postalCodeOrganizer",
                "CNEFE: Organizador de múltiplos CEPs por via",
                KeyEvent.VK_UNDEFINED,
                Shortcut.NONE
            ),
            true
        );
    }

    public static CnefePostalCodeOrganizerAction getInstance() {
        return INSTANCE;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        if (!CnefePlugin.isPluginEnabled()) {
            return;
        }
        CnefePostalCodeOrganizerDialog.showDialog();
    }

    @Override
    protected void updateEnabledState() {
        if (!CnefePlugin.isPluginEnabled()) {
            setEnabled(false);
            return;
        }
        DataSet ds = getLayerManager().getActiveDataSet();
        if (ds == null) {
            setEnabled(false);
            return;
        }
        updateEnabledState(ds.getSelected());
    }

    @Override
    protected void updateEnabledState(Collection<? extends OsmPrimitive> selection) {
        if (!CnefePlugin.isPluginEnabled()) {
            setEnabled(false);
            return;
        }
        DataSet ds = getLayerManager().getActiveDataSet();
        if (ds == null || selection == null || selection.isEmpty()) {
            setEnabled(false);
            return;
        }

        Set<String> distinctNames = new HashSet<>();
        for (OsmPrimitive p : selection) {
            if (p == null || p.isDeleted()) {
                setEnabled(false);
                return;
            }
            if (!isEligibleHighwayWay(p)) {
                setEnabled(false);
                return;
            }
            String name = p.get("name");
            if (name == null || name.trim().isEmpty()) {
                setEnabled(false);
                return;
            }
            distinctNames.add(name.trim());
        }

        setEnabled(distinctNames.size() == 1);
    }

    public static boolean isEligibleHighwayWay(OsmPrimitive p) {
        return p instanceof Way && !p.isDeleted() && p.hasKey("highway")
            && p.get("highway") != null && !p.get("highway").trim().isEmpty();
    }
}
