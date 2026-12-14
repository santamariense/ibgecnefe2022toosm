package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.tools.Shortcut;

import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;
import java.util.Collection;

public class CnefePostalCodeOrganizerAction extends JosmAction {

    private static final CnefePostalCodeOrganizerAction INSTANCE = new CnefePostalCodeOrganizerAction();

    private CnefePostalCodeOrganizerAction() {
        super(
            "Organizar de multiplos CEPs por via",
            "ceps",
            "Organiza múltiplos CEPs por via (postal_code, side:even/odd, left/right) e suas respectivas tags source:*",
            Shortcut.registerShortcut(
                "cnefe:postalCodeOrganizer",
                "CNEFE: Organizar de multiplos CEPs por via",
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
        CnefePostalCodeOrganizerDialog.showDialog();
    }

    @Override
    protected void updateEnabledState() {
        DataSet ds = getLayerManager().getActiveDataSet();
        setEnabled(ds != null);
    }

    @Override
    protected void updateEnabledState(Collection<? extends OsmPrimitive> selection) {
        updateEnabledState();
    }

    public static boolean isEligibleHighwayWay(OsmPrimitive p) {
        return p instanceof Way && !p.isDeleted() && p.hasKey("highway");
    }
}
