package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.coor.LatLon;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.data.validation.Severity;
import org.openstreetmap.josm.data.validation.Test;
import org.openstreetmap.josm.data.validation.TestError;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.layer.OsmDataLayer;
import org.openstreetmap.josm.gui.progress.ProgressMonitor;
import org.openstreetmap.josm.spi.preferences.Config;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

public class CnefePlaceValidatorTest extends Test {

    private static final String GROUP_TITLE = "CNEFE 2022 - Possíveis Nomes de lugares duplicados";
    private final List<OsmPrimitive> subjects = new ArrayList<>();

    public CnefePlaceValidatorTest() {
        super(
            GROUP_TITLE,
            "Detecta lugares com nomes iguais ou parecidos nas camadas abertas."
        );
    }

    @Override
    public void startTest(ProgressMonitor progressMonitor) {
        super.startTest(progressMonitor);
        subjects.clear();
    }

    @Override
    public void visit(Node n) {
        if (CnefePlaceMatcher.isEligiblePlace(n)) {
            subjects.add(n);
        }
    }

    @Override
    public void visit(Way w) {
        if (CnefePlaceMatcher.isEligiblePlace(w)) {
            subjects.add(w);
        }
    }

    @Override
    public void endTest() {
        try {
            double farMeters = Config.getPref().getDouble(CnefeConfigAction.PREF_PLACE_FAR_METERS, 3000.0);

            List<OsmPrimitive> allCandidates = collectAllLayerCandidates();
            Map<OsmPrimitive, LatLon> posCache = new LinkedHashMap<>();
            Map<OsmPrimitive, List<String>> namesCache = new LinkedHashMap<>();

            for (OsmPrimitive p : allCandidates) {
                posCache.put(p, CnefePlaceMatcher.getPosition(p));
                namesCache.put(p, CnefePlaceMatcher.extractNames(p));
            }

            Set<String> reportedPairs = new HashSet<>();

            for (OsmPrimitive subj : subjects) {
                LatLon subjPos = posCache.get(subj);
                List<String> subjNames = namesCache.get(subj);
                if (subjPos == null || subjNames == null || subjNames.isEmpty()) continue;

                List<CnefePlaceMatcher.MatchResult> hits = new ArrayList<>();
                for (OsmPrimitive cand : allCandidates) {
                    CnefePlaceMatcher.MatchResult res = CnefePlaceMatcher.evaluatePair(
                        subj, subjPos, subjNames,
                        cand, posCache.get(cand), namesCache.get(cand),
                        farMeters
                    );
                    if (res != null) {
                        hits.add(res);
                    }
                }

                if (!hits.isEmpty()) {
                    CnefePlaceMatcher.sortMatches(hits);
                    CnefePlaceMatcher.MatchResult top = hits.get(0);

                    String pairKey = buildCanonicalPairKey(subj, top.getCandidate());
                    if (reportedPairs.add(pairKey)) {
                        TestError err = TestError.builder(this, Severity.WARNING, 7300)
                            .message(GROUP_TITLE)
                            .primitives(Arrays.asList(subj, top.getCandidate()))
                            .build();

                        errors.add(err);
                    }
                }
            }
        } finally {
            subjects.clear();
            super.endTest();
        }
    }

    private String buildCanonicalPairKey(OsmPrimitive a, OsmPrimitive b) {
        String idA = System.identityHashCode(a.getDataSet()) + ":" + a.getPrimitiveId().getType() + ":" + a.getPrimitiveId().getUniqueId();
        String idB = System.identityHashCode(b.getDataSet()) + ":" + b.getPrimitiveId().getType() + ":" + b.getPrimitiveId().getUniqueId();
        return (idA.compareTo(idB) <= 0) ? (idA + "|" + idB) : (idB + "|" + idA);
    }

    private List<OsmPrimitive> collectAllLayerCandidates() {
        List<OsmPrimitive> list = new ArrayList<>();
        if (MainApplication.getLayerManager() == null) return list;

        for (OsmDataLayer layer : MainApplication.getLayerManager().getLayersOfType(OsmDataLayer.class)) {
            if (layer.getDataSet() == null) continue;
            for (OsmPrimitive p : layer.getDataSet().allNonDeletedPrimitives()) {
                if (CnefePlaceMatcher.isEligiblePlace(p)) {
                    list.add(p);
                }
            }
        }
        return list;
    }
}
