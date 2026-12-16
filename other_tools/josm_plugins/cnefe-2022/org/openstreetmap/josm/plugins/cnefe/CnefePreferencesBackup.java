package org.openstreetmap.josm.plugins.cnefe;

import org.openstreetmap.josm.spi.preferences.Config;
import org.openstreetmap.josm.tools.Logging;

import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;

public final class CnefePreferencesBackup {

    private static final String PREF_BEFORE_BACKUP_CREATED = "plugins.cnefe.backup.before_cnefe.created";

    private CnefePreferencesBackup() {
    }

    public static Path getPreferencesDirectory() {
        try {
            return Config.getDirs().getPreferencesDirectory(true).toPath();
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao obter diretório de preferências: " + t.getMessage());
            return null;
        }
    }

    /**
     * Cria preferences_antes_cnefe.xml apenas uma vez antes de o plugin começar
     * a modificar preferências, caso preferences.xml já exista.
     */
    public static void ensureBeforePluginBackup() {
        try {
            if (Config.getPref().getBoolean(PREF_BEFORE_BACKUP_CREATED, false)) {
                return;
            }
            Path dir = getPreferencesDirectory();
            if (dir == null) {
                return;
            }
            Path currentPrefs = dir.resolve("preferences.xml");
            Path beforeBackup = dir.resolve("preferences_antes_cnefe.xml");

            if (Files.exists(currentPrefs) && Files.isRegularFile(currentPrefs)) {
                Files.copy(currentPrefs, beforeBackup, StandardCopyOption.REPLACE_EXISTING);
            }
            Config.getPref().putBoolean(PREF_BEFORE_BACKUP_CREATED, true);
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao criar preferences_antes_cnefe.xml: " + t.getMessage());
        }
    }

    /**
     * Grava preferences_ultimo_cnefe.xml sempre que o JOSM é ligado.
     */
    public static void writeLastStartupBackup() {
        try {
            Path dir = getPreferencesDirectory();
            if (dir == null) {
                return;
            }
            Path currentPrefs = dir.resolve("preferences.xml");
            Path lastBackup = dir.resolve("preferences_ultimo_cnefe.xml");

            if (Files.exists(currentPrefs) && Files.isRegularFile(currentPrefs)) {
                Files.copy(currentPrefs, lastBackup, StandardCopyOption.REPLACE_EXISTING);
            }
        } catch (Throwable t) {
            Logging.warn("CNEFE 2022: falha ao criar preferences_ultimo_cnefe.xml: " + t.getMessage());
        }
    }
}
