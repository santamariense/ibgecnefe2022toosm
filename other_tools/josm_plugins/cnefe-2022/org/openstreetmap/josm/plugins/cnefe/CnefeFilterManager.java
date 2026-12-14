package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.data.osm.DataSet;
import org.openstreetmap.josm.data.osm.Filter;
import org.openstreetmap.josm.gui.MainApplication;
import org.openstreetmap.josm.gui.dialogs.FilterDialog;
import org.openstreetmap.josm.gui.dialogs.FilterTableModel;
import org.openstreetmap.josm.gui.layer.LayerManager;
import org.openstreetmap.josm.gui.layer.OsmDataLayer;
import org.openstreetmap.josm.tools.Logging;

import javax.swing.JCheckBoxMenuItem;
import javax.swing.JMenu;
import javax.swing.JMenuItem;
import javax.swing.SwingUtilities;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.Set;

public final class CnefeFilterManager {

    private static final class PresetFilter {
        final String label;
        final String text;
        final String canonicalKey;

        PresetFilter(String label, String text) {
            this.label = label;
            this.text = normalizeExpression(text);
            this.canonicalKey = canonicalize(text);
        }
    }

    private static final List<PresetFilter> PRESET_FILTERS = Collections.unmodifiableList(Arrays.asList(
        new PresetFilter(
            "Estradas e pontos de lugares",
            "(type:node place=*) OR (type:way highway=*)"
        ),
        new PresetFilter(
            "Estradas",
            "type:way highway=*"
        ),
        new PresetFilter(
            "Lugares",
            "type:node place=*"
        ),
        new PresetFilter(
            "Estradas sem nome",
            "type:way highway=* -name=*"
        ),
        new PresetFilter(
            "Endereços e POIs para conflação",
            "(type:way OR type:node) AND (\"addr:housenumber\"=* OR amenity=* OR club=* OR craft=* OR " +
            "healthcare=* OR leisure=* OR \"man_made\"=* OR office=* OR place=farm OR power=* OR " +
            "shop=* OR tourism=*)"
        ),
        new PresetFilter(
            "Pontos de Interesse (POIs)",
            "shop=* OR office=* OR craft=* OR tourism=* OR amenity=* OR healthcare=* OR " +
            "((name=* OR description=*) AND check_date=*)"
        )
    ));

    private static final List<JCheckBoxMenuItem> menuItems = new ArrayList<>();
    private static boolean listenerRegistered = false;
    private static boolean installingNow = false;

    private CnefeFilterManager() {
    }

    private static String normalizeExpression(String expr) {
        if (expr == null) {
            return "";
        }
        return expr.replaceAll("\\s+", " ").trim();
    }

    private static String canonicalize(String expr) {
        if (expr == null) {
            return "";
        }
        String s = expr.replace("\"", "")
                       .replaceAll("\\s+", " ")
                       .trim()
                       .toLowerCase(Locale.ROOT);
        if (s.startsWith("(") && s.endsWith(")") && hasBalancedOuterParens(s)) {
            s = s.substring(1, s.length() - 1).trim();
        }
        return s;
    }

    private static boolean hasBalancedOuterParens(String s) {
        if (s.length() < 2 || s.charAt(0) != '(' || s.charAt(s.length() - 1) != ')') {
            return false;
        }
        int depth = 0;
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '(') depth++;
            else if (c == ')') {
                depth--;
                if (depth == 0 && i < s.length() - 1) {
                    return false;
                }
            }
        }
        return depth == 0;
    }

    public static void ensurePresetFiltersInstalled() {
        registerLayerListenerIfNeeded();

        if (installingNow) {
            return;
        }

        FilterTableModel model = getFilterTableModel();
        if (model == null) {
            return;
        }

        installingNow = true;
        try {
            deduplicatePresetsInModel(model);

            boolean addedAny = false;
            for (PresetFilter preset : PRESET_FILTERS) {
                if (!existsInModel(model, preset)) {
                    Filter filter = new Filter();
                    filter.text = preset.text;
                    filter.enable = false;
                    filter.hiding = true;
                    filter.inverted = true;
                    model.addFilter(filter);
                    addedAny = true;
                }
            }

            if (addedAny) {
                notifyModelAndApply(model);
            }
        } finally {
            installingNow = false;
        }
        syncMenuCheckboxes();
    }

    private static boolean existsInModel(FilterTableModel model, PresetFilter preset) {
        return findFilterIndex(model, preset) >= 0;
    }

    private static void deduplicatePresetsInModel(FilterTableModel model) {
        Set<String> seenKeys = new HashSet<>();
        List<Integer> rowsToRemove = new ArrayList<>();

        for (int i = 0; i < model.getRowCount(); i++) {
            String expr = extractExpressionAtRow(model, i);
            if (expr == null || expr.isEmpty()) continue;
            String key = canonicalize(expr);
            for (PresetFilter preset : PRESET_FILTERS) {
                if (Objects.equals(key, preset.canonicalKey)) {
                    if (!seenKeys.add(preset.canonicalKey)) {
                        rowsToRemove.add(i);
                    }
                    break;
                }
            }
        }

        if (!rowsToRemove.isEmpty()) {
            Collections.sort(rowsToRemove, Collections.reverseOrder());
            for (int rowIdx : rowsToRemove) {
                removeRowFromModel(model, rowIdx);
            }
        }
    }

    private static void removeRowFromModel(FilterTableModel model, int rowIdx) {
        try {
            Method removeFilter = model.getClass().getMethod("removeFilter", int.class);
            removeFilter.invoke(model, rowIdx);
            return;
        } catch (Throwable ignored) {
        }
        try {
            Object target = resolveFilterBackingObject(model);
            if (removeFilterFromTarget(target, rowIdx)) {
                return;
            }
        } catch (Throwable ignored) {
        }
    }

    private static boolean removeFilterFromTarget(Object target, int rowIdx) {
        if (target == null) return false;
        Class<?> clazz = target.getClass();
        while (clazz != null) {
            for (Field field : clazz.getDeclaredFields()) {
                if (List.class.isAssignableFrom(field.getType())) {
                    try {
                        field.setAccessible(true);
                        Object listObj = field.get(target);
                        if (listObj instanceof List<?>) {
                            List<?> list = (List<?>) listObj;
                            if (rowIdx >= 0 && rowIdx < list.size() && list.get(rowIdx) instanceof Filter) {
                                list.remove(rowIdx);
                                return true;
                            }
                        }
                    } catch (Throwable ignored) {
                    }
                }
            }
            clazz = clazz.getSuperclass();
        }
        return false;
    }

    private static void registerLayerListenerIfNeeded() {
        if (listenerRegistered || MainApplication.getLayerManager() == null) {
            return;
        }
        listenerRegistered = true;
        MainApplication.getLayerManager().addLayerChangeListener(new LayerManager.LayerChangeListener() {
            @Override
            public void layerAdded(LayerManager.LayerAddEvent e) {
                SwingUtilities.invokeLater(CnefeFilterManager::ensurePresetFiltersInstalled);
            }

            @Override
            public void layerRemoving(LayerManager.LayerRemoveEvent e) {
                SwingUtilities.invokeLater(CnefeFilterManager::syncMenuCheckboxes);
            }

            @Override
            public void layerOrderChanged(LayerManager.LayerOrderChangeEvent e) {
                SwingUtilities.invokeLater(CnefeFilterManager::syncMenuCheckboxes);
            }
        });
    }

    public static JMenu createShowOnlyFilterSubmenu() {
        JMenu submenu = new JMenu("Filtro Mostrar Apenas");
        menuItems.clear();

        for (PresetFilter preset : PRESET_FILTERS) {
            JCheckBoxMenuItem item = new JCheckBoxMenuItem(preset.label);
            item.addActionListener(e -> toggleShowOnly(preset, item.isSelected()));
            menuItems.add(item);
            submenu.add(item);
        }

        submenu.addSeparator();

        JMenuItem disableAllItem = new JMenuItem("Desativar todos os filtros (mostrar todos os dados)");
        disableAllItem.addActionListener(e -> disableAllFilters());
        submenu.add(disableAllItem);

        ensurePresetFiltersInstalled();
        syncMenuCheckboxes();
        return submenu;
    }

    private static Filter ensureSinglePresetExists(FilterTableModel model, PresetFilter preset) {
        int idx = findFilterIndex(model, preset);
        if (idx >= 0) {
            Filter existing = getFilterAtRow(model, idx);
            if (existing != null) {
                return existing;
            }
        }
        Filter created = new Filter();
        created.text = preset.text;
        created.enable = false;
        created.hiding = true;
        created.inverted = true;
        model.addFilter(created);
        return created;
    }

    private static void toggleShowOnly(PresetFilter targetPreset, boolean activate) {
        FilterTableModel model = getFilterTableModel();
        if (model == null) {
            return;
        }

        ensureSinglePresetExists(model, targetPreset);
        int targetRow = findFilterIndex(model, targetPreset);
        Filter targetFilter = targetRow >= 0 ? getFilterAtRow(model, targetRow) : null;

        if (activate) {
            // Desativa todos os demais filtros na tabela para o "Mostrar Apenas" valer sozinho
            for (int i = 0; i < model.getRowCount(); i++) {
                if (i == targetRow) continue;
                Filter otherFilter = getFilterAtRow(model, i);
                setEnabledFlag(model, i, otherFilter, false);
            }

            if (targetFilter != null) {
                targetFilter.text = targetPreset.text;
            }
            // Aplica na ordem: primeiro E=true, depois H=true e I=true
            setShowOnlyOrdered(model, targetRow, targetFilter, true);
        } else {
            setShowOnlyOrdered(model, targetRow, targetFilter, false);
        }

        notifyModelAndApply(model);
        syncMenuCheckboxes();
    }

    public static void disableAllFilters() {
        FilterTableModel model = getFilterTableModel();
        if (model == null) {
            return;
        }

        for (int i = 0; i < model.getRowCount(); i++) {
            Filter f = getFilterAtRow(model, i);
            setEnabledFlag(model, i, f, false);
        }

        notifyModelAndApply(model);
        syncMenuCheckboxes();
    }

    private static void setShowOnlyOrdered(FilterTableModel model, int row, Filter f, boolean showOnly) {
        if (showOnly) {
            setEnabledFlag(model, row, f, true);
            setHideAndInvertFlags(model, row, f, true, true);
        } else {
            setEnabledFlag(model, row, f, false);
        }
    }

    private static void setEnabledFlag(FilterTableModel model, int row, Filter f, boolean enable) {
        if (f != null) {
            f.enable = enable;
        }
        setBooleanFlagInModel(model, row, enable, 0, "E", "ENABLE");
    }

    private static void setHideAndInvertFlags(FilterTableModel model, int row, Filter f, boolean hiding, boolean inverted) {
        if (f != null) {
            f.hiding = hiding;
            f.inverted = inverted;
        }
        setBooleanFlagInModel(model, row, hiding, 1, "H", "HID");
        setBooleanFlagInModel(model, row, inverted, 2, "I", "INV");
    }

    private static void setBooleanFlagInModel(
            FilterTableModel model,
            int row,
            boolean value,
            int fallbackBoolOrdinal,
            String exactUpper,
            String prefixUpper) {
        if (model == null || row < 0 || row >= model.getRowCount()) {
            return;
        }

        List<Integer> boolCols = new ArrayList<>();
        for (int col = 0; col < model.getColumnCount(); col++) {
            Object current = model.getValueAt(row, col);
            if (current instanceof Boolean) {
                boolCols.add(col);
                String colName = model.getColumnName(col);
                if (colName != null) {
                    String upper = colName.trim().toUpperCase(Locale.ROOT);
                    if (upper.equals(exactUpper) || upper.startsWith(prefixUpper)) {
                        try {
                            model.setValueAt(value, row, col);
                            return;
                        } catch (Throwable ignored) {
                        }
                    }
                }
            }
        }

        if (fallbackBoolOrdinal >= 0 && fallbackBoolOrdinal < boolCols.size()) {
            try {
                model.setValueAt(value, row, boolCols.get(fallbackBoolOrdinal));
            } catch (Throwable ignored) {
            }
        }
    }

    private static void syncMenuCheckboxes() {
        FilterTableModel model = getFilterTableModel();
        SwingUtilities.invokeLater(() -> {
            for (int i = 0; i < menuItems.size() && i < PRESET_FILTERS.size(); i++) {
                JCheckBoxMenuItem item = menuItems.get(i);
                PresetFilter preset = PRESET_FILTERS.get(i);
                boolean showOnlyActive = false;
                if (model != null) {
                    int idx = findFilterIndex(model, preset);
                    if (idx >= 0) {
                        Filter f = getFilterAtRow(model, idx);
                        showOnlyActive = f != null && f.enable && f.hiding && f.inverted;
                    }
                }
                item.setSelected(showOnlyActive);
            }
        });
    }

    private static int findFilterIndex(FilterTableModel model, PresetFilter preset) {
        for (int i = 0; i < model.getRowCount(); i++) {
            String expr = extractExpressionAtRow(model, i);
            if (matchesPresetExpression(expr, preset)) {
                return i;
            }
        }
        return -1;
    }

    private static String extractExpressionAtRow(FilterTableModel model, int row) {
        Filter f = getFilterAtRow(model, row);
        if (f != null && f.text != null && !f.text.isEmpty()) {
            return f.text;
        }
        for (int col = 0; col < model.getColumnCount(); col++) {
            Object val = model.getValueAt(row, col);
            if (val instanceof Filter) {
                Filter fv = (Filter) val;
                if (fv.text != null && !fv.text.isEmpty()) {
                    return fv.text;
                }
            } else if (val instanceof String) {
                String s = ((String) val).trim();
                if (!s.isEmpty() && (s.contains("=") || s.contains("type:") || s.contains("OR") || s.contains("AND"))) {
                    return s;
                }
            }
        }
        return null;
    }

    private static boolean matchesPresetExpression(String expr, PresetFilter preset) {
        if (expr == null || expr.isEmpty()) {
            return false;
        }
        return Objects.equals(normalizeExpression(expr), preset.text)
            || Objects.equals(canonicalize(expr), preset.canonicalKey);
    }

    private static Filter getFilterAtRow(FilterTableModel model, int row) {
        if (model == null || row < 0 || row >= model.getRowCount()) {
            return null;
        }
        for (int col = 0; col < model.getColumnCount(); col++) {
            Object val = model.getValueAt(row, col);
            if (val instanceof Filter) {
                return (Filter) val;
            }
        }
        Object target = resolveFilterBackingObject(model);
        if (target != null) {
            Class<?> clazz = target.getClass();
            while (clazz != null) {
                for (Field field : clazz.getDeclaredFields()) {
                    if (List.class.isAssignableFrom(field.getType())) {
                        try {
                            field.setAccessible(true);
                            Object listObj = field.get(target);
                            if (listObj instanceof List<?>) {
                                List<?> list = (List<?>) listObj;
                                if (row >= 0 && row < list.size() && list.get(row) instanceof Filter) {
                                    return (Filter) list.get(row);
                                }
                            }
                        } catch (Throwable ignored) {
                        }
                    }
                }
                clazz = clazz.getSuperclass();
            }
        }
        return null;
    }

    private static Object resolveFilterBackingObject(FilterTableModel model) {
        if (model == null) return null;
        Class<?> clazz = model.getClass();
        while (clazz != null) {
            for (Field field : clazz.getDeclaredFields()) {
                String name = field.getName().toLowerCase(Locale.ROOT);
                if (name.contains("filtermodel") || name.equals("model")) {
                    try {
                        field.setAccessible(true);
                        Object inner = field.get(model);
                        if (inner != null) {
                            return inner;
                        }
                    } catch (Throwable ignored) {
                    }
                }
            }
            clazz = clazz.getSuperclass();
        }
        return model;
    }

    private static FilterTableModel getFilterTableModel() {
        try {
            if (MainApplication.getMap() == null) {
                return null;
            }
            FilterDialog dialog = MainApplication.getMap().filterDialog;
            if (dialog == null) {
                return null;
            }
            return dialog.getFilterModel();
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao acessar o modelo da janela de Filtros: " + t.getMessage());
            return null;
        }
    }

    private static void notifyModelAndApply(FilterTableModel model) {
        SwingUtilities.invokeLater(() -> {
            try {
                model.fireTableDataChanged();
            } catch (Throwable ignored) {
            }
            refreshDatasetFilters(model);
        });
    }

    private static void refreshDatasetFilters(FilterTableModel model) {
        try {
            if (model != null) {
                try {
                    Method execForce = model.getClass().getMethod("executeFilters", boolean.class);
                    execForce.invoke(model, true);
                } catch (NoSuchMethodException e) {
                    try {
                        Method exec = model.getClass().getMethod("executeFilters");
                        exec.invoke(model);
                    } catch (NoSuchMethodException ignored) {
                    }
                }
            }

            Object backing = resolveFilterBackingObject(model);
            if (backing != null && backing != model) {
                try {
                    Method execBacking = backing.getClass().getMethod("executeFilters");
                    execBacking.invoke(backing);
                } catch (NoSuchMethodException ignored) {
                }
            }

            if (MainApplication.getLayerManager() != null) {
                for (OsmDataLayer layer : MainApplication.getLayerManager().getLayersOfType(OsmDataLayer.class)) {
                    DataSet ds = layer.getDataSet();
                    if (ds != null) {
                        for (Method m : ds.getClass().getMethods()) {
                            if (m.getName().equals("updateDisabledState") && m.getParameterCount() == 0) {
                                m.invoke(ds);
                            }
                        }
                    }
                }
            }

            if (MainApplication.getMap() != null && MainApplication.getMap().mapView != null) {
                MainApplication.getMap().mapView.repaint();
            }
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao reaplicar filtros no DataSet: " + t.getMessage());
        }
    }
}
