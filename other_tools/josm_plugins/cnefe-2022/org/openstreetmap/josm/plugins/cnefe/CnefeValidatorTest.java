package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.command.ChangePropertyCommand;
import org.openstreetmap.josm.command.Command;
import org.openstreetmap.josm.command.DeleteCommand;
import org.openstreetmap.josm.command.SequenceCommand;
import org.openstreetmap.josm.data.coor.LatLon;
import org.openstreetmap.josm.data.osm.Node;
import org.openstreetmap.josm.data.osm.OsmPrimitive;
import org.openstreetmap.josm.data.osm.Way;
import org.openstreetmap.josm.data.validation.Severity;
import org.openstreetmap.josm.data.validation.Test;
import org.openstreetmap.josm.data.validation.TestError;
import org.openstreetmap.josm.gui.progress.ProgressMonitor;
import org.openstreetmap.josm.spi.preferences.Config;

import java.text.Normalizer;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

public class CnefeValidatorTest extends Test {

    private final List<OsmPrimitive> collectedPrimitives = new ArrayList<>();
    private final List<TestError> detectedErrors = new ArrayList<>();

    private static final Set<String> STOP_WORDS = new HashSet<>(Arrays.asList(
        "loja", "lojas", "ltda", "me", "epp", "sa", "s/a", "advogados", "advogado",
        "comercio", "com", "de", "da", "do", "e", "e/ou", "servicos", "servico", "ltda."
    ));

    public CnefeValidatorTest() {
        // Nome base que define a raiz dos erros do validador no JOSM
        super("CNEFE 2022", "Flags close geometries sharing identical classification or identity tags based on configured threshold.");
    }

    @Override
    public void startTest(ProgressMonitor progressMonitor) {
        super.startTest(progressMonitor);
        collectedPrimitives.clear();
        detectedErrors.clear();
    }

    public List<TestError> getDetectedErrors() {
        return Collections.unmodifiableList(detectedErrors);
    }

    @Override
    public void visit(Node n) {
        if (!n.isDeleted() && hasTargetTag(n)) {
            collectedPrimitives.add(n);
        }
    }

    @Override
    public void visit(Way w) {
        if (!w.isDeleted() && hasTargetTag(w)) {
            collectedPrimitives.add(w);
        }
    }

    @Override
    public void endTest() {
        try {
            double maxDistance = Config.getPref().getDouble(CnefeConfigAction.PREF_DISTANCE, 30.0);
            boolean checkDuplicateIbge = Config.getPref().getBoolean(CnefeConfigAction.PREF_CHECK_DUPLICATE_IBGE, false);
            boolean requireIbgeOn102And103 = Config.getPref().getBoolean(CnefeConfigAction.PREF_REQUIRE_IBGE_ON_102_103, true);

            for (int i = 0; i < collectedPrimitives.size(); i++) {
                OsmPrimitive p1 = collectedPrimitives.get(i);
                LatLon loc1 = getCenter(p1);
                if (loc1 == null) continue;

                for (int j = i + 1; j < collectedPrimitives.size(); j++) {
                    OsmPrimitive p2 = collectedPrimitives.get(j);
                    LatLon loc2 = getCenter(p2);
                    if (loc2 == null) continue;

                    String hn1 = p1.get("addr:housenumber");
                    String hn2 = p2.get("addr:housenumber");
                    boolean hasHn1 = (hn1 != null && !hn1.trim().isEmpty());
                    boolean hasHn2 = (hn2 != null && !hn2.trim().isEmpty());

                    if (hasHn1 && hasHn2 && !hn1.equals(hn2)) {
                        continue;
                    }

                    double distance = loc1.greatCircleDistance(loc2);

                    boolean sharedIbgeMatch = false;
                    if (checkDuplicateIbge) {
                        String ibgeStr1 = getIbgeCode(p1);
                        String ibgeStr2 = getIbgeCode(p2);
                        if (ibgeStr1 != null && ibgeStr2 != null) {
                            Set<String> set1 = parseIbgeCodes(ibgeStr1);
                            Set<String> set2 = parseIbgeCodes(ibgeStr2);
                            if (!Collections.disjoint(set1, set2)) {
                                sharedIbgeMatch = true;
                            }
                        }
                    }

                    boolean hasCodUnico1 = hasCodUnicoEndereco(p1);
                    boolean hasCodUnico2 = hasCodUnicoEndereco(p2);
                    boolean exactlyOneHasCodUnico = hasCodUnico1 ^ hasCodUnico2;
                    boolean allowedFor102And103 = !requireIbgeOn102And103 || exactlyOneHasCodUnico;

                    boolean similarNameMatch = false;
                    if (distance <= maxDistance && allowedFor102And103) {
                        String name1 = p1.get("name");
                        String name2 = p2.get("name");
                        if (areNamesSimilar(name1, name2)) {
                            similarNameMatch = true;
                        }
                    }

                    boolean commonTagMatch = distance <= maxDistance
                        && allowedFor102And103
                        && shareMatchingTag(p1, p2);

                    if (sharedIbgeMatch || similarNameMatch || commonTagMatch) {
                        OsmPrimitive older = (p1.getId() < p2.getId()) ? p1 : p2;
                        OsmPrimitive newer = (p1.getId() < p2.getId()) ? p2 : p1;

                        TestError err;
                        if (sharedIbgeMatch) {
                            err = TestError.builder(this, Severity.WARNING, 101)
                                .message(
                                    "CNEFE 2022 - IBGE:COD_UNICO_ENDERECO — resolver valor duplicado"
                                )
                                .primitives(Arrays.asList(p1, p2))
                                .fix(() -> buildMergeCommand(older, newer))
                                .build();
                        } else if (similarNameMatch) {
                            err = TestError.builder(this, Severity.WARNING, 102)
                                .message(
                                    String.format("CNEFE 2022 - Nomes Similares (<%.0fm)", maxDistance),
                                    "Nomes similares / potenciais duplicados — Verificar similaridade"
                                )
                                .primitives(Arrays.asList(p1, p2))
                                .fix(() -> buildMergeCommand(older, newer))
                                .build();
                        } else {
                            err = TestError.builder(this, Severity.WARNING, 103)
                                .message(
                                    String.format("CNEFE 2022 - Proximidade e Tags Comuns (<%.0fm)", maxDistance),
                                    "Proximidade e tags comuns — Fundir duplicado"
                                )
                                .primitives(Arrays.asList(p1, p2))
                                .fix(() -> buildMergeCommand(older, newer))
                                .build();
                        }

                        errors.add(err);
                        detectedErrors.add(err);
                    }
                }
            }
        } finally {
            collectedPrimitives.clear();
            super.endTest();
        }
    }

    private boolean hasCodUnicoEndereco(OsmPrimitive p) {
        String v = p.get("IBGE:COD_UNICO_ENDERECO");
        return v != null && !v.trim().isEmpty();
    }

    private SequenceCommand buildMergeCommand(OsmPrimitive older, OsmPrimitive newer) {
        List<Command> cmds = new ArrayList<>();
        for (String key : newer.keySet()) {
            if (!older.hasKey(key)) {
                cmds.add(new ChangePropertyCommand(older, key, newer.get(key)));
            }
        }
        cmds.add(new DeleteCommand(newer));
        return new SequenceCommand(String.format("CNEFE: Fundir (Manter ID #%d, Absorver ID #%d)", older.getId(), newer.getId()), cmds);
    }

    private String getIbgeCode(OsmPrimitive p) {
        String v = p.get("IBGE:COD_UNICO_ENDERECO");
        if (v != null && !v.trim().isEmpty()) return v;
        v = p.get("IBGE:CODIGO_UNICO_ENDERECO");
        if (v != null && !v.trim().isEmpty()) return v;
        return null;
    }

    private boolean areNamesSimilar(String rawName1, String rawName2) {
        if (rawName1 == null || rawName2 == null) return false;
        Set<String> tokens1 = extractSignificantTokens(rawName1);
        Set<String> tokens2 = extractSignificantTokens(rawName2);

        if (tokens1.isEmpty() || tokens2.isEmpty()) return false;

        for (String t1 : tokens1) {
            for (String t2 : tokens2) {
                if (t1.equals(t2)) return true;
                if (t1.length() >= 4 && t2.length() >= 4) {
                    if (t1.contains(t2) || t2.contains(t1)) return true;
                }
            }
        }
        return false;
    }

    private Set<String> extractSignificantTokens(String raw) {
        Set<String> tokens = new HashSet<>();
        if (raw == null) return tokens;
        String normalized = Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replaceAll("\\p{InCombiningDiacriticalMarks}+", "")
            .toLowerCase(Locale.ROOT)
            .replaceAll("[^a-z0-9\\s]", " ");

        for (String word : normalized.split("\\s+")) {
            word = word.trim();
            if (word.length() > 1 && !STOP_WORDS.contains(word)) {
                tokens.add(word);
            }
        }
        return tokens;
    }

    private Set<String> parseIbgeCodes(String raw) {
        Set<String> codes = new HashSet<>();
        if (raw == null || raw.trim().isEmpty()) return codes;
        String[] parts = raw.split(";");
        for (String part : parts) {
            part = part.trim();
            if (part.contains("-")) {
                String[] rangeParts = part.split("-");
                if (rangeParts.length == 2) {
                    try {
                        long start = Long.parseLong(rangeParts[0].trim());
                        long end = Long.parseLong(rangeParts[1].trim());
                        if (start <= end && (end - start) <= 1000) {
                            for (long l = start; l <= end; l++) {
                                codes.add(String.valueOf(l));
                            }
                        } else {
                            codes.add(part);
                        }
                    } catch (NumberFormatException e) {
                        codes.add(part);
                    }
                } else {
                    codes.add(part);
                }
            } else {
                codes.add(part);
            }
        }
        return codes;
    }

    private LatLon getCenter(OsmPrimitive p) {
        if (p instanceof Node) {
            return ((Node) p).getCoor();
        } else if (p instanceof Way) {
            return p.getBBox().getCenter();
        }
        return null;
    }

    private boolean hasTargetTag(OsmPrimitive p) {
        return p.hasKey("addr:housenumber") ||
               p.hasKey("IBGE:COD_UNICO_ENDERECO") ||
               p.hasKey("IBGE:CODIGO_UNICO_ENDERECO") ||
               p.hasKey("amenity") ||
               p.hasKey("craft") ||
               p.hasKey("office") ||
               p.hasKey("shop") ||
               p.hasKey("tourism") ||
               p.hasKey("healthcare") ||
               "farm".equals(p.get("place"));
    }

    private boolean shareMatchingTag(OsmPrimitive p1, OsmPrimitive p2) {
        Set<String> keysToCompare = new HashSet<>(Arrays.asList(
            "addr:housenumber", "amenity", "craft", "office", "shop", "tourism", "healthcare", "place", "brand"
        ));

        for (String key : keysToCompare) {
            String val1 = p1.get(key);
            String val2 = p2.get(key);
            if (val1 != null && !val1.isEmpty() && val1.equals(val2)) {
                return true;
            }
        }
        return false;
    }
}
