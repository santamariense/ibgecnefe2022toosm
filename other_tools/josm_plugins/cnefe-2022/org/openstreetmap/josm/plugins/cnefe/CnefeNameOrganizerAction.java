package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.actions.JosmAction;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.tools.Shortcut;

import javax.swing.JOptionPane;
import java.awt.event.ActionEvent;
import java.awt.event.KeyEvent;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Objects;

public class CnefeNameOrganizerAction extends JosmAction {

    public enum ScopeType {
        STREETS_HIGHWAY, // todos type:way com highway=*
        PLACES           // todos com place=*
    }

    private static final CnefeNameOrganizerAction INSTANCE = new CnefeNameOrganizerAction();

    public static final List<String> NAME_TAGS = Collections.unmodifiableList(Arrays.asList(
        "name",
        "alt_name",
        "old_name",
        "loc_name",
        "official_name",
        "short_name"
    ));

    private CnefeNameOrganizerAction() {
        super(
            "Organizador de nomes",
            "name_sign",
            "Organiza nomes de ruas (type:way highway=*) com a mesma tag name=*",
            Shortcut.registerShortcut(
                "cnefe:nameOrganizer",
                "CNEFE: Organizador de nomes",
                KeyEvent.VK_UNDEFINED,
                Shortcut.NONE
            ),
            true
        );
        setEnabled(false);
    }

    public static CnefeNameOrganizerAction getInstance() {
        return INSTANCE;
    }

    public static boolean hasNonEmptyTag(OsmPrimitive prim, String key) {
        if (prim == null || prim.isDeleted() || !prim.hasTag(key)) {
            return false;
        }
        String val = prim.get(key);
        return val != null && !val.trim().isEmpty();
    }

    public static boolean matchesScope(OsmPrimitive prim, ScopeType scope) {
        if (prim == null || prim.isDeleted() || scope == null) {
            return false;
        }
        if (scope == ScopeType.STREETS_HIGHWAY) {
            return (prim instanceof Way) && hasNonEmptyTag(prim, "highway");
        }
        return hasNonEmptyTag(prim, "place");
    }

    public static boolean matchesSelectionScope(OsmPrimitive prim, ScopeType scope) {
        if (prim == null || prim.isDeleted() || scope == null) {
            return false;
        }
        if (scope == ScopeType.STREETS_HIGHWAY) {
            return (prim instanceof Way) && hasNonEmptyTag(prim, "highway");
        }
        return (prim instanceof Node) && hasNonEmptyTag(prim, "place");
    }

    public static boolean hasIdenticalAllNameTags(OsmPrimitive prim, Map<String, String> expectedByTag) {
        if (prim == null || prim.isDeleted() || expectedByTag == null) {
            return false;
        }
        for (String tag : NAME_TAGS) {
            String expected = normalizeTagForComparison(expectedByTag.get(tag));
            String actual = normalizeTagForComparison(prim.get(tag));
            if (!Objects.equals(expected, actual)) {
                return false;
            }
        }
        return true;
    }

    private static boolean isValidStreetNameSelection(Collection<? extends OsmPrimitive> selection) {
        if (!CnefePlugin.isPluginEnabled() || selection == null || selection.isEmpty()) {
            return false;
        }

        String expectedName = null;
        for (OsmPrimitive prim : selection) {
            if (!(prim instanceof Way) || prim.isDeleted()) {
                return false;
            }
            if (!hasNonEmptyTag(prim, "highway") || !hasNonEmptyTag(prim, "name")) {
                return false;
            }
            String currentName = normalizeTagForComparison(prim.get("name"));
            if (currentName == null) {
                return false;
            }
            if (expectedName == null) {
                expectedName = currentName;
            } else if (!Objects.equals(expectedName, currentName)) {
                return false;
            }
        }
        return true;
    }

    @Override
    protected void updateEnabledState(Collection<? extends OsmPrimitive> selection) {
        setEnabled(isValidStreetNameSelection(selection));
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        List<OsmPrimitive> selected = getSelectedPrimitives();
        if (!isValidStreetNameSelection(selected)) {
            setEnabled(false);
            JOptionPane.showMessageDialog(
                MainApplication.getMainFrame(),
                "Selecione uma type:way com highway=* e name=*, ou várias delas com a mesma tag name=*.",
                "CNEFE 2022 - Organizador de Nomes",
                JOptionPane.WARNING_MESSAGE
            );
            return;
        }

        CnefeNameOrganizerDialog dialog = new CnefeNameOrganizerDialog(selected, ScopeType.STREETS_HIGHWAY);
        dialog.setVisible(true);
    }

    public static String normalizeTagForComparison(String val) {
        if (val == null) return null;
        String trimmed = val.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private List<OsmPrimitive> getSelectedPrimitives() {
        List<OsmPrimitive> list = new ArrayList<>();
        if (MainApplication.getLayerManager() != null && MainApplication.getLayerManager().getActiveData() != null) {
            for (Object obj : MainApplication.getLayerManager().getActiveData().getSelected()) {
                if (obj instanceof OsmPrimitive) {
                    list.add((OsmPrimitive) obj);
                }
            }
        }
        return list;
    }
}
