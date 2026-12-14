package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.coor.LatLon;
import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.event.AbstractDatasetChangedEvent;
import org.openstreetmap.josm.data.osm.event.DataChangedEvent;
import org.openstreetmap.josm.data.osm.event.DataSetListener;
import org.openstreetmap.josm.data.osm.event.NodeMovedEvent;
import org.openstreetmap.josm.data.osm.event.PrimitivesAddedEvent;
import org.openstreetmap.josm.data.osm.event.PrimitivesRemovedEvent;
import org.openstreetmap.josm.data.osm.event.RelationMembersChangedEvent;
import org.openstreetmap.josm.data.osm.event.TagsChangedEvent;
import org.openstreetmap.josm.data.osm.event.WayNodesChangedEvent;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.Notification;
import org.openstreetmap.josm.gui.layer.LayerManager;
import org.openstreetmap.josm.gui.layer.OsmDataLayer;
import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.ImageProvider;

import javax.swing.SwingUtilities;
import javax.swing.Timer;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

public final class CnefePlaceLiveMonitor implements DataSetListener, LayerManager.LayerChangeListener {

    private static final CnefePlaceLiveMonitor INSTANCE = new CnefePlaceLiveMonitor();

    private final Set<DataSet> attachedDataSets = Collections.newSetFromMap(new ConcurrentHashMap<>());
    private final Set<OsmPrimitive> pendingSubjects = Collections.newSetFromMap(new ConcurrentHashMap<>());
    private final Set<String> notifiedKeys = Collections.newSetFromMap(new ConcurrentHashMap<>());
    private final Timer debounceTimer;

    private CnefePlaceLiveMonitor() {
        debounceTimer = new Timer(700, e -> flushPending());
        debounceTimer.setRepeats(false);
    }

    public static CnefePlaceLiveMonitor getInstance() {
        return INSTANCE;
    }

    public void start() {
        if (MainApplication.getLayerManager() == null) return;
        MainApplication.getLayerManager().addLayerChangeListener(this);
        syncLayers();
    }

    public void syncLayers() {
        if (MainApplication.getLayerManager() == null) return;
        Set<DataSet> current = new HashSet<>();
        for (OsmDataLayer layer : MainApplication.getLayerManager().getLayersOfType(OsmDataLayer.class)) {
            if (layer.getDataSet() != null) {
                current.add(layer.getDataSet());
                if (attachedDataSets.add(layer.getDataSet())) {
                    layer.getDataSet().addDataSetListener(this);
                }
            }
        }
        for (DataSet old : new ArrayList<>(attachedDataSets)) {
            if (!current.contains(old)) {
                old.removeDataSetListener(this);
                attachedDataSets.remove(old);
            }
        }
    }

    private boolean isLiveEnabled() {
        return Config.getPref().getBoolean(CnefeConfigAction.PREF_PLACE_LIVE, true);
    }

    private void scheduleCheck(Iterable<? extends OsmPrimitive> primitives) {
        if (!isLiveEnabled() || primitives == null) return;
        boolean added = false;
        for (OsmPrimitive p : primitives) {
            if (p != null && !p.isDeleted() && p.hasKey("place")) {
                pendingSubjects.add(p);
                added = true;
            }
        }
        if (added) {
            SwingUtilities.invokeLater(debounceTimer::restart);
        }
    }

    private void flushPending() {
        if (!isLiveEnabled()) {
            pendingSubjects.clear();
            return;
        }

        List<OsmPrimitive> toCheck = new ArrayList<>(pendingSubjects);
        pendingSubjects.clear();
        if (toCheck.isEmpty()) return;

        double farMeters = Config.getPref().getDouble(CnefeConfigAction.PREF_PLACE_FAR_METERS, 3000.0);

        List<OsmPrimitive> candidates = new ArrayList<>();
        for (OsmDataLayer layer : MainApplication.getLayerManager().getLayersOfType(OsmDataLayer.class)) {
            if (layer.getDataSet() == null) continue;
            for (OsmPrimitive p : layer.getDataSet().allNonDeletedPrimitives()) {
                if (CnefePlaceMatcher.isEligiblePlace(p)) {
                    candidates.add(p);
                }
            }
        }

        Map<OsmPrimitive, LatLon> posCache = new LinkedHashMap<>();
        Map<OsmPrimitive, List<String>> namesCache = new LinkedHashMap<>();
        for (OsmPrimitive c : candidates) {
            posCache.put(c, CnefePlaceMatcher.getPosition(c));
            namesCache.put(c, CnefePlaceMatcher.extractNames(c));
        }

        for (OsmPrimitive subj : toCheck) {
            if (!CnefePlaceMatcher.isEligiblePlace(subj)) continue;
            LatLon subjPos = posCache.get(subj);
            List<String> subjNames = namesCache.get(subj);
            if (subjPos == null || subjNames == null || subjNames.isEmpty()) continue;

            List<CnefePlaceMatcher.MatchResult> hits = new ArrayList<>();
            for (OsmPrimitive cand : candidates) {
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

                String alertKey = subj.getPrimitiveId() + "|" + top.getCandidate().getPrimitiveId() + "|" + top.getLevel().name();
                if (notifiedKeys.add(alertKey)) {
                    String msg = String.format(
                        "<b>CNEFE 2022 - Possíveis Nomes de lugares duplicados</b><br>%s: \"%s\" ↔ \"%s\" (%.0f m)",
                        top.getLevel().getLabel(),
                        top.getSubjectName(),
                        top.getCandidateName(),
                        top.getDistanceMeters()
                    );
                    Notification n = new Notification(msg)
                        .setIcon(ImageProvider.get("warning-small"))
                        .setDuration(6000);
                    n.show();
                }
            }
        }
    }

    @Override
    public void primitivesAdded(PrimitivesAddedEvent event) {
        scheduleCheck(event.getPrimitives());
    }

    @Override
    public void tagsChanged(TagsChangedEvent event) {
        scheduleCheck(Collections.singletonList(event.getPrimitive()));
    }

    @Override
    public void nodeMoved(NodeMovedEvent event) {
        scheduleCheck(Collections.singletonList(event.getNode()));
    }

    @Override
    public void wayNodesChanged(WayNodesChangedEvent event) {
        scheduleCheck(Collections.singletonList(event.getChangedWay()));
    }

    @Override
    public void relationMembersChanged(RelationMembersChangedEvent event) {
    }

    @Override
    public void primitivesRemoved(PrimitivesRemovedEvent event) {
    }

    @Override
    public void otherDatasetChange(AbstractDatasetChangedEvent event) {
    }

    @Override
    public void dataChanged(DataChangedEvent event) {
        if (event != null && event.getDataset() != null) {
            scheduleCheck(event.getDataset().allNonDeletedPrimitives());
        }
    }

    @Override
    public void layerAdded(LayerManager.LayerAddEvent e) {
        syncLayers();
    }

    @Override
    public void layerRemoving(LayerManager.LayerRemoveEvent e) {
        syncLayers();
    }

    @Override
    public void layerOrderChanged(LayerManager.LayerOrderChangeEvent e) {
        syncLayers();
    }
}
