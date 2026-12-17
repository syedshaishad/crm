#include <stdio.h>
#include <windows.h>

typedef const char* (*version_fn)(void);
typedef char* (*normalize_fn)(const char*);
typedef void* (*session_new_fn)(const char*);
typedef void (*session_free_fn)(void*);
typedef char* (*session_base_fn)(void*);
typedef void (*free_fn)(char*);

int main(void) {
    HMODULE h = LoadLibraryA("crm_core.dll");
    if (!h) { printf("load failed: %lu\n", GetLastError()); return 1; }

    version_fn version = (version_fn) GetProcAddress(h, "crm_core_version");
    normalize_fn normalize = (normalize_fn) GetProcAddress(h, "crm_normalize_url");
    session_new_fn session_new = (session_new_fn) GetProcAddress(h, "crm_session_new");
    session_free_fn session_free = (session_free_fn) GetProcAddress(h, "crm_session_free");
    session_base_fn session_base = (session_base_fn) GetProcAddress(h, "crm_session_base_url");
    free_fn string_free = (free_fn) GetProcAddress(h, "crm_string_free");

    if (!version || !normalize || !session_new || !session_free || !session_base || !string_free) {
        printf("missing symbol\n"); return 1;
    }

    printf("version=%s\n", version());

    char* r = normalize("crm.example.com/");
    printf("normalize=%s\n", r);
    string_free(r);

    r = normalize("ftp://example.com");
    printf("reject=%s\n", r);
    string_free(r);

    void* s = session_new("https://crm.example.com/sub");
    if (!s) { printf("session_new failed\n"); return 1; }
    r = session_base(s);
    printf("base=%s\n", r);
    string_free(r);
    session_free(s);
    FreeLibrary(h);
    return 0;
}
