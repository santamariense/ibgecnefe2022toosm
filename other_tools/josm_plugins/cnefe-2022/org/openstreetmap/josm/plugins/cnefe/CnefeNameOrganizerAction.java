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
            "Organiza nomes de ruas (type:way highway=*) ou lugares (place=*) com as mesmas tags de nome",
            Shortcut.registerShortcut(
                "cnefe:nameOrganizer",
                "CNEFE: Organizador de nomes",
                KeyEvent.VK_UNDEFINED,
                Shortcut.NONE
            ),
            true
        );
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

    private static ScopeType detectScope(OsmPrimitive prim) {
        boolean isStreetWay = (prim instanceof Way) && hasNonEmptyTag(prim, "highway");
        boolean isPlace = hasNonEmptyTag(prim, "place");

        if (isStreetWay && !isPlace) {
            return ScopeType.STREETS_HIGHWAY;
        }
        if (isPlace && !isStreetWay) {
            return ScopeType.PLACES;
        }
        return null;
    }

    @Override
    public void actionPerformed(ActionEvent e) {
        List<OsmPrimitive> selected = getSelectedPrimitives();
        if (selected.isEmpty()) {
            JOptionPane.showMessageDialog(
                MainApplication.getMainFrame(),
                "Selecione 1 ou mais objetos: todos type:way com highway=* ou todos com place=* (com as mesmas tags de nome).",
                "CNEFE 2022 - Organizador de Nomes",
                JOptionPane.INFORMATION_MESSAGE
            );
            return;
        }

        ScopeType firstScope = detectScope(selected.get(0));
        if (firstScope == null) {
            JOptionPane.showMessageDialog(
                MainApplication.getMainFrame(),
                "Esta ferramenta aplica-se apenas a:\n" +
                "• Todos type:way com highway=*\n" +
                "• Ou todos com place=*",
                "CNEFE 2022 - Organizador de Nomes",
                JOptionPane.WARNING_MESSAGE
            );
            return;
        }

        for (int i = 1; i < selected.size(); i++) {
            OsmPrimitive other = selected.get(i);
            if (!matchesScope(other, firstScope)) {
                JOptionPane.showMessageDialog(
                    MainApplication.getMainFrame(),
                    "Todos os objetos selecionados devem pertencer ao mesmo grupo:\n" +
                    "• Todos type:way com highway=*\n" +
                    "• Ou todos com place=*",
                    "CNEFE 2022 - Organizador de Nomes",
                    JOptionPane.WARNING_MESSAGE
                );
                return;
            }
        }

        if (selected.size() > 1) {
            OsmPrimitive reference = selected.get(0);
            for (int i = 1; i < selected.size(); i++) {
                OsmPrimitive other = selected.get(i);
                for (String tag : NAME_TAGS) {
                    String refVal = normalizeTagForComparison(reference.get(tag));
                    String otherVal = normalizeTagForComparison(other.get(tag));
                    if (!Objects.equals(refVal, otherVal)) {
                        JOptionPane.showMessageDialog(
                            MainApplication.getMainFrame(),
                            String.format(
                                "Os objetos selecionados devem ter as mesmas tags de nome.\n" +
                                "Diferença na tag '%s' entre %s #%d e %s #%d.",
                                tag,
                                reference.getType().getAPIName(), reference.getId(),
                                other.getType().getAPIName(), other.getId()
                            ),
                            "CNEFE 2022 - Organizador de Nomes",
                            JOptionPane.WARNING_MESSAGE
                        );
                        return;
                    }
                }
            }
        }

        CnefeNameOrganizerDialog dialog = new CnefeNameOrganizerDialog(selected, firstScope);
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
