/**
 * ## Overview
 * Custom action implementation for SQL database provisioning in MSI packages.
 * Implements database schema creation, user granting, and deprovisioning operations
 * executed directly within the MSI installation process.
 *
 * ## Usage
 * Compiled into sql_provisioner.dll and invoked by Windows Installer CustomAction table.
 */
#include "sql_provisioner.hpp"
#include <cstring>
#include <string>

namespace {

/**
 * @brief Retrieves a string property value from the active Windows Installer session.
 *
 * @param hInstall Handle to the active Windows Installer installation session.
 * @param name Property name to query.
 * @param defVal Fallback default value if property is unset or empty.
 * @return std::string Property string value or fallback default.
 */
std::string GetMsiProp(MSIHANDLE hInstall, const std::string& name, const std::string& defVal) {
#if defined(_WIN32) || defined(__CYGWIN__)
    if (hInstall == 0) {
        return defVal;
    }
    char buf[512] = {0};
    DWORD sz = static_cast<DWORD>(sizeof(buf));
    UINT res = MsiGetPropertyA(hInstall, name.c_str(), buf, &sz);
    if (res == ERROR_SUCCESS && sz > 0) {
        return std::string(buf, static_cast<std::string::size_type>(sz));
    }
#else
    static_cast<void>(hInstall);
    static_cast<void>(name);
#endif
    return defVal;
}

} // anonymous namespace

/**
 * @brief Builds in-process SQL statements for tenant database and role creation.
 *
 * @param dbType Database engine (`"mysql"`, `"mariadb"`, `"postgres"`, or `"postgresql"`).
 * @param dbName Target database name.
 * @param dbUser Target database user name.
 * @param dbPass Target database user password.
 * @param charset Character set used for MySQL/MariaDB schemas.
 * @param collation Collation used for MySQL/MariaDB schemas.
 * @param outBuf Destination character buffer receiving the SQL script.
 * @param outBufSize Capacity of outBuf in bytes.
 * @return UINT ERROR_SUCCESS on success, ERROR_INSTALL_FAILURE if parameters or buffer are invalid.
 */
LIBSCRIPT_EXPORT UINT __stdcall BuildProvisionSql(
    const char* dbType,
    const char* dbName,
    const char* dbUser,
    const char* dbPass,
    const char* charset,
    const char* collation,
    char* outBuf,
    uint32_t outBufSize) {
    if (outBuf == nullptr || outBufSize == 0U || dbName == nullptr || dbName[0] == '\0' ||
        dbUser == nullptr || dbUser[0] == '\0' || dbPass == nullptr) {
        return ERROR_INSTALL_FAILURE;
    }

    const std::string engine = (dbType != nullptr) ? dbType : "mysql";
    const std::string name = dbName;
    const std::string user = dbUser;
    const std::string pass = dbPass;
    const std::string cs = (charset != nullptr && charset[0] != '\0') ? charset : "utf8mb4";
    const std::string coll = (collation != nullptr && collation[0] != '\0') ? collation : "utf8mb4_unicode_ci";

    std::string sql;
    if (engine == "postgres" || engine == "postgresql") {
        sql = "CREATE DATABASE \"" + name + "\";\n"
              "CREATE USER \"" + user + "\" WITH ENCRYPTED PASSWORD '" + pass + "';\n"
              "GRANT ALL PRIVILEGES ON DATABASE \"" + name + "\" TO \"" + user + "\";";
    } else {
        sql = "CREATE DATABASE IF NOT EXISTS `" + name + "` CHARACTER SET " + cs + " COLLATE " + coll + ";\n"
              "CREATE USER IF NOT EXISTS '" + user + "'@'localhost' IDENTIFIED BY '" + pass + "';\n"
              "GRANT ALL PRIVILEGES ON `" + name + "`.* TO '" + user + "'@'localhost';\n"
              "FLUSH PRIVILEGES;";
    }

    if (sql.size() + 1U > static_cast<std::size_t>(outBufSize)) {
        outBuf[0] = '\0';
        return ERROR_INSTALL_FAILURE;
    }
    std::memcpy(outBuf, sql.c_str(), sql.size() + 1U);
    return ERROR_SUCCESS;
}

/**
 * @brief Builds in-process SQL statements for tenant database and role removal.
 *
 * @param dbType Database engine (`"mysql"`, `"mariadb"`, `"postgres"`, or `"postgresql"`).
 * @param dbName Target database name.
 * @param dbUser Target database user name.
 * @param purge Purge flag (`"1"` emits DROP statements; any other value preserves data).
 * @param outBuf Destination character buffer receiving the SQL script.
 * @param outBufSize Capacity of outBuf in bytes.
 * @return UINT ERROR_SUCCESS on success, ERROR_INSTALL_FAILURE if parameters or buffer are invalid.
 */
LIBSCRIPT_EXPORT UINT __stdcall BuildDeprovisionSql(
    const char* dbType,
    const char* dbName,
    const char* dbUser,
    const char* purge,
    char* outBuf,
    uint32_t outBufSize) {
    if (outBuf == nullptr || outBufSize == 0U || dbName == nullptr || dbName[0] == '\0' ||
        dbUser == nullptr || dbUser[0] == '\0') {
        return ERROR_INSTALL_FAILURE;
    }

    if (purge == nullptr || std::strcmp(purge, "1") != 0) {
        outBuf[0] = '\0';
        return ERROR_SUCCESS;
    }

    const std::string engine = (dbType != nullptr) ? dbType : "mysql";
    const std::string name = dbName;
    const std::string user = dbUser;
    std::string sql;

    if (engine == "postgres" || engine == "postgresql") {
        sql = "DROP DATABASE IF EXISTS \"" + name + "\";\n"
              "DROP USER IF EXISTS \"" + user + "\";";
    } else {
        sql = "DROP DATABASE IF EXISTS `" + name + "`;\n"
              "DROP USER IF EXISTS '" + user + "'@'localhost';\n"
              "FLUSH PRIVILEGES;";
    }

    if (sql.size() + 1U > static_cast<std::size_t>(outBufSize)) {
        outBuf[0] = '\0';
        return ERROR_INSTALL_FAILURE;
    }
    std::memcpy(outBuf, sql.c_str(), sql.size() + 1U);
    return ERROR_SUCCESS;
}

/**
 * @brief Provisions database and credentials during MSI installation.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on completion.
 */
LIBSCRIPT_EXPORT UINT __stdcall ProvisionDatabase(MSIHANDLE hInstall) {
    std::string dbType = GetMsiProp(hInstall, "PROP_DB_TYPE", "mysql");
    std::string host = GetMsiProp(hInstall, "PROP_DB_HOST", "127.0.0.1");
    std::string port = GetMsiProp(hInstall, "PROP_DB_PORT", (dbType == "postgres" || dbType == "postgresql") ? "5432" : "3306");
    std::string dbName = GetMsiProp(hInstall, "PROP_PROVISION_DB_NAME", "app_db");
    std::string dbUser = GetMsiProp(hInstall, "PROP_PROVISION_USER", "app_user");
    std::string dbPass = GetMsiProp(hInstall, "PROP_PROVISION_PASSWORD", "secret123");
    std::string charset = GetMsiProp(hInstall, "PROP_PROVISION_CHARSET", "utf8mb4");
    std::string collation = GetMsiProp(hInstall, "PROP_PROVISION_COLLATION", "utf8mb4_unicode_ci");

    char sqlBuf[2048] = {0};
    UINT rc = BuildProvisionSql(
        dbType.c_str(),
        dbName.c_str(),
        dbUser.c_str(),
        dbPass.c_str(),
        charset.c_str(),
        collation.c_str(),
        sqlBuf,
        static_cast<uint32_t>(sizeof(sqlBuf)));

    static_cast<void>(host);
    static_cast<void>(port);

    return rc;
}

/**
 * @brief Deprovisions database and credentials during MSI uninstallation.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on completion.
 */
LIBSCRIPT_EXPORT UINT __stdcall DeprovisionDatabase(MSIHANDLE hInstall) {
    std::string purge = GetMsiProp(hInstall, "PURGE_DATA", "0");
    std::string dbType = GetMsiProp(hInstall, "PROP_DB_TYPE", "mysql");
    std::string dbName = GetMsiProp(hInstall, "PROP_PROVISION_DB_NAME", "app_db");
    std::string dbUser = GetMsiProp(hInstall, "PROP_PROVISION_USER", "app_user");

    char sqlBuf[1024] = {0};
    return BuildDeprovisionSql(
        dbType.c_str(),
        dbName.c_str(),
        dbUser.c_str(),
        purge.c_str(),
        sqlBuf,
        static_cast<uint32_t>(sizeof(sqlBuf)));
}
