package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.coor.LatLon;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;

import java.text.Normalizer;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

public final class CnefePlaceMatcher {

    public enum MatchLevel {
        DUPLICATE("Nome idêntico/similar"),
        SIMILAR("Nome similar");

        private final String label;

        MatchLevel(String label) {
            this.label = label;
        }

        public String getLabel() {
            return label;
        }
    }

    public static final class MatchResult {
        private final OsmPrimitive candidate;
        private final MatchLevel level;
        private final String subjectName;
        private final String candidateName;
        private final double distanceMeters;

        public MatchResult(OsmPrimitive candidate, MatchLevel level, String subjectName, String candidateName, double distanceMeters) {
            this.candidate = candidate;
            this.level = level;
            this.subjectName = subjectName;
            this.candidateName = candidateName;
            this.distanceMeters = distanceMeters;
        }

        public OsmPrimitive getCandidate() {
            return candidate;
        }

        public MatchLevel getLevel() {
            return level;
        }

        public String getSubjectName() {
            return subjectName;
        }

        public String getCandidateName() {
            return candidateName;
        }

        public double getDistanceMeters() {
            return distanceMeters;
        }
    }

    private static final double EARTH_RADIUS_METERS = 6371008.8;

    private static final List<String> NAME_KEYS = Arrays.asList(
        "name", "alt_name", "old_name", "official_name", "short_name", "loc_name"
    );

    private static final Set<String> IGNORED_WORDS = new HashSet<>(Arrays.asList(
        "de", "da", "do", "das", "dos", "e",
        "fazenda", "sitio", "povoado", "chacara", "corrego", "comunidade",
        "vila", "assentamento", "lugarejo", "sede", "rio", "propriedade",
        "bairro", "quadra", "regiao", "aldeia", "estancia", "igarape",
        "loteamento", "aglomerado", "lote", "rancho", "serra", "condominio"
    ));

    private CnefePlaceMatcher() {
    }

    public static boolean isEligiblePlace(OsmPrimitive p) {
        if (p == null || p.isDeleted() || p.isIncomplete()) {
            return false;
        }
        if (!(p instanceof Node) && !(p instanceof Way)) {
            return false;
        }
        String placeVal = p.get("place");
        if (placeVal == null || placeVal.trim().isEmpty()) {
            return false;
        }
        return !extractNames(p).isEmpty();
    }

    public static LatLon getPosition(OsmPrimitive p) {
        if (p == null) return null;
        if (p instanceof Node) {
            Node n = (Node) p;
            if (!n.isLatLonKnown()) return null;
            LatLon ll = n.getCoor();
            if (ll == null || Double.isNaN(ll.lat()) || Double.isNaN(ll.lon())) return null;
            return ll;
        }
        if (p instanceof Way) {
            Way w = (Way) p;
            double sumLat = 0.0;
            double sumLon = 0.0;
            int count = 0;
            for (Node n : w.getNodes()) {
                if (n != null && !n.isIncomplete() && n.isLatLonKnown()) {
                    LatLon ll = n.getCoor();
                    if (ll != null && !Double.isNaN(ll.lat()) && !Double.isNaN(ll.lon())) {
                        sumLat += ll.lat();
                        sumLon += ll.lon();
                        count++;
                    }
                }
            }
            if (count == 0) return null;
            return new LatLon(sumLat / count, sumLon / count);
        }
        return null;
    }

    public static double haversineMeters(LatLon a, LatLon b) {
        double lat1 = Math.toRadians(a.lat());
        double lat2 = Math.toRadians(b.lat());
        double dLat = Math.toRadians(b.lat() - a.lat());
        double dLon = Math.toRadians(b.lon() - a.lon());

        double sinLat = Math.sin(dLat / 2.0);
        double sinLon = Math.sin(dLon / 2.0);

        double h = sinLat * sinLat + Math.cos(lat1) * Math.cos(lat2) * sinLon * sinLon;
        double c = 2.0 * Math.atan2(Math.sqrt(Math.min(1.0, h)), Math.sqrt(Math.max(0.0, 1.0 - h)));
        return EARTH_RADIUS_METERS * c;
    }

    public static List<String> extractNames(OsmPrimitive p) {
        Map<String, String> uniqueByKey = new LinkedHashMap<>();
        for (String key : NAME_KEYS) {
            String rawVal = p.get(key);
            if (rawVal == null || rawVal.trim().isEmpty()) continue;
            for (String part : rawVal.split(";")) {
                String cleaned = part.trim();
                if (cleaned.isEmpty()) continue;
                String normKey = buildCleanName(cleaned);
                String dedupKey = !normKey.isEmpty() ? normKey : cleaned.toLowerCase(Locale.ROOT);
                uniqueByKey.putIfAbsent(dedupKey, cleaned);
            }
        }
        return new ArrayList<>(uniqueByKey.values());
    }

    public static String normalizeText(String raw) {
        if (raw == null || raw.trim().isEmpty()) return "";
        return Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replaceAll("\\p{InCombiningDiacriticalMarks}+", "")
            .toLowerCase(Locale.ROOT)
            .replaceAll("[^a-z0-9\\s]", " ")
            .replaceAll("\\s+", " ")
            .trim();
    }

    public static String buildCleanName(String raw) {
        String normalized = normalizeText(raw);
        if (normalized.isEmpty()) return "";

        List<String> kept = new ArrayList<>();
        for (String word : normalized.split("\\s+")) {
            String w = word.trim();
            if (!w.isEmpty() && !IGNORED_WORDS.contains(w)) {
                kept.add(w);
            }
        }
        return String.join(" ", kept);
    }

    private static boolean isExactSameName(String nameA, String nameB) {
        String cleanA = buildCleanName(nameA);
        String cleanB = buildCleanName(nameB);
        if (!cleanA.isEmpty() && cleanA.equals(cleanB)) {
            return true;
        }
        return normalizeText(nameA).equals(normalizeText(nameB)) && !normalizeText(nameA).isEmpty();
    }

    private static boolean isSimilarName(String nameA, String nameB) {
        String cleanA = buildCleanName(nameA);
        String cleanB = buildCleanName(nameB);
        if (cleanA.isEmpty() || cleanB.isEmpty()) return false;
        if (cleanA.equals(cleanB)) return true;

        int minLen = Math.min(cleanA.length(), cleanB.length());
        int maxLen = Math.max(cleanA.length(), cleanB.length());
        if (minLen < 4) return false;

        // Contenção direta apenas quando o nome menor tem ao menos 5 caracteres
        if (minLen >= 5 && (cleanA.contains(cleanB) || cleanB.contains(cleanA))) {
            return true;
        }

        int lenDiff = Math.abs(cleanA.length() - cleanB.length());
        int dist = levenshteinDistance(cleanA, cleanB);

        // Permite pequenas variações ou trocas de letras (ex.: "borracas" vs "barrocas", "magnu" vs "magalu")
        if (lenDiff <= 2) {
            if (maxLen <= 6 && dist <= 2) return true;
            if (maxLen > 6 && dist <= 2) return true;
            if (maxLen >= 8 && dist <= 3 && lenDiff <= 1) return true;
        }

        return false;
    }

    private static int levenshteinDistance(String a, String b) {
        int[] prev = new int[b.length() + 1];
        int[] curr = new int[b.length() + 1];
        for (int j = 0; j <= b.length(); j++) prev[j] = j;

        for (int i = 1; i <= a.length(); i++) {
            curr[0] = i;
            for (int j = 1; j <= b.length(); j++) {
                int cost = (a.charAt(i - 1) == b.charAt(j - 1)) ? 0 : 1;
                curr[j] = Math.min(
                    Math.min(curr[j - 1] + 1, prev[j] + 1),
                    prev[j - 1] + cost
                );
            }
            int[] tmp = prev;
            prev = curr;
            curr = tmp;
        }
        return prev[b.length()];
    }

    public static MatchResult evaluatePair(
        OsmPrimitive subject,
        LatLon subjPos,
        List<String> subjNames,
        OsmPrimitive candidate,
        LatLon candPos,
        List<String> candNames,
        double farMeters
    ) {
        if (subject == null || candidate == null || subject == candidate) return null;
        if (subject.getPrimitiveId().equals(candidate.getPrimitiveId()) && subject.getDataSet() == candidate.getDataSet()) {
            return null;
        }
        if (candidate.getDataSet() == null) return null;
        if (subjPos == null || candPos == null) return null;
        if (subjNames == null || subjNames.isEmpty() || candNames == null || candNames.isEmpty()) return null;

        double dist = haversineMeters(subjPos, candPos);
        if (dist > farMeters) return null;

        for (String sName : subjNames) {
            for (String cName : candNames) {
                if (isExactSameName(sName, cName)) {
                    return new MatchResult(candidate, MatchLevel.DUPLICATE, sName, cName, dist);
                }
            }
        }

        for (String sName : subjNames) {
            for (String cName : candNames) {
                if (isSimilarName(sName, cName)) {
                    return new MatchResult(candidate, MatchLevel.SIMILAR, sName, cName, dist);
                }
            }
        }

        return null;
    }

    public static void sortMatches(List<MatchResult> matches) {
        matches.sort((a, b) -> {
            int lvlCmp = Integer.compare(a.getLevel().ordinal(), b.getLevel().ordinal());
            if (lvlCmp != 0) return lvlCmp;
            return Double.compare(a.getDistanceMeters(), b.getDistanceMeters());
        });
    }
}
