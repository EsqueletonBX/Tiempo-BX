#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
;@Ahk2Exe-SetName Tiempo BX
;@Ahk2Exe-SetDescription Instalador de Tiempo BX
;@Ahk2Exe-SetCompanyName EsqueletonBX
;@Ahk2Exe-SetCopyright © 2026 EsqueletonBX
;@Ahk2Exe-SetVersion 1.1.0
;@Ahk2Exe-SetMainIcon TiempoBX.ico
; ══════════════════════════════════════════════════════════════════════
;  INSTALADOR DE RELOJ MODERNO  ·  AutoHotkey v2.0.35
;
;  Para generarlo:
;   1. Compilá TiempoBX.ahk  →  TiempoBX.exe
;   2. Dejá en la misma carpeta: TiempoBX-Instalador.ahk, TiempoBX.exe y TiempoBX.ico
;   3. Compilá TiempoBX-Instalador.ahk   →  TiempoBX-Instalador.exe  (es el único archivo que se comparte)
;
;  Instala solo para el usuario actual, así que no pide permisos de administrador.
;  Parámetros:  /silencioso   instala o actualiza sin mostrar nada
;               /abrir        con /silencioso, abre el programa al terminar
;               /desinstalar  desinstala  (con /silencioso, sin preguntar)
; ══════════════════════════════════════════════════════════════════════

; ── Datos del programa: para otra app alcanza con cambiar esto y el FileInstall de Copia() ──
global APP := "Tiempo BX"
global VERSION := "1.1.0"                  ; subila en cada versión nueva, igual que arriba
global EDITOR := "EsqueletonBX"
global CLAVE := "TiempoBX"           ; nombre interno: no lo cambies entre versiones
global EXE := "TiempoBX.exe"
global DATOS := A_AppData "\TiempoBX"   ; ajustes, ciudades y la copia del último pronóstico

global CARPETA := EnvGet("LOCALAPPDATA") "\Programs\" APP
global REG_APP := "HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\" CLAVE
global CLAVES_VIEJAS := ["TiempoModerno"]         ; cómo se llamaba antes: se saca esa instalación y se traen sus ajustes
global REG_INICIO := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
global ACCESO_MENU := A_Programs "\" APP ".lnk", ACCESO_ESCR := A_Desktop "\" APP ".lnk"

; el instalador sale en el idioma de Windows: español si Windows está en español, si no en inglés
global INGLES := (DllCall("GetUserDefaultUILanguage", "ushort") & 0x3FF) != 0x0A
Tx(es, en) => INGLES ? en : es
; lo que cambia en Windows y lo que se conecta a internet: se muestra antes de instalar
global AVISO := Tx("Trae el pronóstico de Open-Meteo con la ubicación de tus ciudades. Arranca con Windows junto a la hora para avisarte si va a llover. Busca actualizaciones en GitHub, sin mandar datos tuyos. Todo se apaga en Ajustes.", "It gets the forecast from Open-Meteo using your cities' location. It starts with Windows next to the clock to tell you if it's going to rain. It looks for updates on GitHub without sending personal data. All of it can be turned off in Settings.")
global PRIVACIDAD := "https://esqueletonbx.github.io/privacidad.html"
silencioso := false, abrir := false, quitar := A_ScriptName = "Desinstalar.exe"
for a in A_Args {
    if (a = "/silencioso")
        silencioso := true
    else if (a = "/abrir")
        abrir := true
    else if (a = "/desinstalar")
        quitar := true
}
if silencioso {
    try {
        if quitar
            Desinstala(false)
        else
            Instala(FileExist(ACCESO_ESCR) != "")
        mal := 0
    } catch
        mal := 1
    ExitApp(mal)
}
Ventana.Abre(quitar)

; ══════════════════════════ INSTALAR ══════════════════════════════════
Instala(escritorio) {
    if !A_IsCompiled
        throw Error("Compilá TiempoBX-Instalador.ahk antes de usarlo")
    DirCreate(CARPETA)
    global estabaAbierto := CierraApp()                     ; si estaba abierto, se vuelve a abrir al terminar (antes quedaba cerrado)
    QuitaAnterior()
    if (v := QuitaNombreViejo()) && (!estabaAbierto || v = 1)
        estabaAbierto := v                                  ; la de antes estaba abierta: la nueva se abre igual (a la vista o en segundo plano)
    Copia(CARPETA "\" EXE)
    if (A_ScriptFullPath != CARPETA "\Desinstalar.exe")
        FileCopy(A_ScriptFullPath, CARPETA "\Desinstalar.exe", 1)      ; el mismo programa sirve para desinstalar
    Acceso(ACCESO_MENU)
    if escritorio
        Acceso(ACCESO_ESCR)
    else if FileExist(ACCESO_ESCR)
        FileDelete(ACCESO_ESCR)
    ; esto es lo que la hace aparecer en Configuración > Aplicaciones
    un := '"' CARPETA '\Desinstalar.exe" /desinstalar'
    for k, v in Map("DisplayName", APP, "DisplayVersion", VERSION, "Publisher", EDITOR, "DisplayIcon", CARPETA "\" EXE
        , "InstallLocation", CARPETA, "InstallDate", FormatTime(, "yyyyMMdd"), "UninstallString", un, "QuietUninstallString", un " /silencioso")
        RegWrite(v, "REG_SZ", REG_APP, k)
    kb := (FileGetSize(CARPETA "\" EXE) + FileGetSize(CARPETA "\Desinstalar.exe")) // 1024
    for k, v in Map("EstimatedSize", kb, "NoModify", 1, "NoRepair", 1)
        RegWrite(v, "REG_DWORD", REG_APP, k)
    AvisaMenu()
    arg := (abrir || estabaAbierto = 1) ? "" : estabaAbierto ? " /fondo" : "-"     ; si estaba en segundo plano, vuelve igual
    if (arg != "-")
        try Run('"' CARPETA "\" EXE '"' arg, CARPETA)
}
; si el acceso directo ya está bien no lo toca: al rehacerlo, Windows lo desancla del menú Inicio
Acceso(lnk) {
    des := ""
    if FileExist(lnk)
        try FileGetShortcut(lnk, &des)
    if (des != CARPETA "\" EXE)
        FileCreateShortcut(CARPETA "\" EXE, lnk, CARPETA, , APP, CARPETA "\" EXE)
}
; si antes se instaló con otro nombre, saca lo viejo para que no quede duplicada
QuitaAnterior() {
    vieja := RTrim(RegRead(REG_APP, "InstallLocation", ""), "\")
    if (vieja = "" || vieja = CARPETA || !InStr(vieja, EnvGet("LOCALAPPDATA") "\Programs\"))
        return
    exeV := RegRead(REG_APP, "DisplayIcon", ""), nom := RegRead(REG_APP, "DisplayName", "")
    if (InStr(exeV, vieja "\") = 1)
        CierraApp(exeV)
    else
        exeV := ""
    for f in [exeV, vieja "\Desinstalar.exe", nom = "" ? "" : A_Programs "\" nom ".lnk", nom = "" ? "" : A_Desktop "\" nom ".lnk"]
        if (f != "" && f != A_ScriptFullPath)
            try FileDelete(f)
    try DirDelete(vieja)                                    ; solo si quedó vacía
    if InStr(RegRead(REG_INICIO, CLAVE, ""), vieja "\")
        RegWrite('"' CARPETA "\" EXE '" /fondo', "REG_SZ", REG_INICIO, CLAVE)
}
; Si estaba instalado con el nombre de antes (Tiempo Moderno): se cierra, se borra esa copia con sus accesos,
; su arranque con Windows y su entrada en Aplicaciones, y las ciudades y los ajustes pasan a la carpeta nueva.
; Devuelve 0 si no estaba abierto, 1 si estaba a la vista, 2 si estaba en segundo plano
QuitaNombreViejo() {
    estado := 0
    for cv in CLAVES_VIEJAS {
        reg := "HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\" cv
        vieja := RTrim(RegRead(reg, "InstallLocation", ""), "\"), nom := RegRead(reg, "DisplayName", ""), exeV := RegRead(reg, "DisplayIcon", "")
        if (vieja != "" && InStr(vieja, EnvGet("LOCALAPPDATA") "\Programs\") && vieja != CARPETA) {
            if (InStr(exeV, vieja "\") = 1 && (e := CierraApp(exeV)))
                estado := e
            for f in [exeV, vieja "\Desinstalar.exe", nom = "" ? "" : A_Programs "\" nom ".lnk", nom = "" ? "" : A_Desktop "\" nom ".lnk"]
                if (f != "" && f != A_ScriptFullPath)
                    try FileDelete(f)
            try DirDelete(vieja)                            ; solo si quedó vacía
        }
        if InStr(RegRead(REG_INICIO, cv, ""), "\")         ; arrancaba con Windows: sigue arrancando, con el nombre nuevo
            try RegWrite('"' CARPETA "\" EXE '" /fondo', "REG_SZ", REG_INICIO, CLAVE), RegDelete(REG_INICIO, cv)
        try RegDeleteKey(reg)
        datosV := A_AppData "\" cv
        if (DirExist(datosV) && !DirExist(DATOS))
            try DirMove(datosV, DATOS)
    }
    return estado
}
Copia(destino) {
    loop 10 {                                               ; el archivo puede tardar un instante en liberarse
        try {
            DirCreate(CARPETA)                              ; por si la estaba borrando una desinstalación reciente
            FileInstall("TiempoBX.exe", destino, 1)
            return
        } catch Error as e
            Sleep(200)
    }
    throw Error(Tx("No se pudo copiar el programa. Cerrá Tiempo BX con «Salir» en su ícono junto a la hora e intentá de nuevo", "Couldn't copy the program. Close Tiempo BX with “Exit” on its icon by the clock and try again"))
}

; ══════════════════════════ DESINSTALAR ═══════════════════════════════
Desinstala(borraDatos) {
    CierraApp()
    ; el inicio automático solo se quita si apunta a esta instalación
    if InStr(RegRead(REG_INICIO, CLAVE, ""), CARPETA)
        RegDelete(REG_INICIO, CLAVE)
    for f in [ACCESO_MENU, ACCESO_ESCR, CARPETA "\" EXE]
        if FileExist(f)
            loop 10 {
                try {
                    FileDelete(f)
                    break
                } catch
                    Sleep(200)
            }
    if FileExist(CARPETA "\" EXE)
        throw Error(Tx("No se pudo borrar el programa. Cerrá Tiempo BX con «Salir» en su ícono junto a la hora e intentá de nuevo", "Couldn't delete the program. Close Tiempo BX with “Exit” on its icon by the clock and try again"))
    if borraDatos
        for f in ["config.ini", "ciudades.txt", "errores.txt"]
            try FileDelete(DATOS "\" f)
    if borraDatos
        try DirDelete(DATOS "\cache", true)
    if borraDatos
        try DirDelete(DATOS)
    try RegDeleteKey(REG_APP)
    AvisaMenu()
    OnExit(BorraResto)
}
BorraResto(*) {                                             ; un programa no puede borrarse a sí mismo: lo hace Windows al cerrarse
    if !FileExist(CARPETA "\Desinstalar.exe")
        return
    ; si en el medio se volvió a instalar, no toca nada
    orden := 'ping -n 3 127.0.0.1 >nul & if not exist "' CARPETA '\' EXE '" (del /q "' CARPETA '\Desinstalar.exe" & rmdir "' CARPETA '")'
    try Run(A_ComSpec ' /s /c "' orden '"', A_Temp, "Hide")
}

CierraApp(ruta := "") {                                 ; devuelve 0 si no estaba abierto, 1 si estaba a la vista, 2 si estaba en segundo plano
    DetectHiddenWindows(false)
    if (ruta = "")
        ruta := CARPETA "\" EXE
    estaba := WinExist("ahk_class AutoHotkeyGUI ahk_exe " ruta) ? 1 : 0
    DetectHiddenWindows(true)
    if (!estaba && WinExist("ahk_exe " ruta))
        estaba := 2
    for h in WinGetList("ahk_class AutoHotkey ahk_exe " ruta)
        try PostMessage(0x10, , , , h)                      ; cierre normal, así guarda los ajustes
    loop 25 {
        if !WinExist("ahk_exe " ruta)
            return estaba
        Sleep(100)
    }
    for h in WinGetList("ahk_exe " ruta)
        try ProcessClose(WinGetPID(h))
    Sleep(300)
    return estaba
}
AvisaMenu() => DllCall("shell32\SHChangeNotify", "int", 0x08000000, "uint", 0, "ptr", 0, "ptr", 0)

; ══════════════════════════ VENTANA ═══════════════════════════════════
class Ventana {
    static Abre(quitar) {
        this.anterior := RegRead(REG_APP, "DisplayVersion", "")
        this.quitar := quitar
        g := this.g := Gui("-MinimizeBox -MaximizeBox", quitar ? Tx("Desinstalar ", "Uninstall ") APP : Tx("Instalar ", "Install ") APP)
        g.BackColor := "202020", g.MarginX := 0, g.MarginY := 0
        for q in [[20, 1], [33, 2], [35, 0x202020]]         ; barra oscura, esquinas redondeadas, mismo color
            try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "int", q[1], "int*", q[2], "int", 4)
        try {
            if A_IsCompiled
                g.Add("Picture", "x28 y26 w64 h64 Icon1", A_ScriptFullPath)
            else
                g.Add("Picture", "x28 y26 w64 h64", "TiempoBX.ico")
        }
        this.tit := this.Texto(APP, 110, 28, 330, 32, 17, "FFFFFF", "Segoe UI Semibold")
        this.sub := this.Texto("", 110, 62, 330, 24, 10, "B8B8B8")
        this.men := this.Texto("", 28, 112, 412, 44, 10, "D8D8D8")
        this.c1 := this.Casilla(162)
        this.barra := g.Add("Progress", "x28 y176 w412 h6 Background3A3A3A c60CDFF Hidden")
        this.av := this.Texto(AVISO, 28, 196, 412, 64, 9, "A8A8A8")
        this.pv := this.Texto(Tx("Política de privacidad", "Privacy policy"), 28, 262, 200, 20, 9, "60CDFF")
        this.pv.OnEvent("Click", (*) => Run(PRIVACIDAD))
        this.sec := this.Boton(208, "2D2D2D", "FFFFFF"), this.pri := this.Boton(328, "60CDFF", "101010")
        g.Add("Button", "x-90 y0 w20 h20 Default", "").OnEvent("Click", (*) => this.pri.v.Call())
        g.OnEvent("Close", (*) => ExitApp()), g.OnEvent("Escape", (*) => ExitApp())
        if quitar
            this.PantQuitar()
        else
            this.PantInicio()
        g.Show("w468 h352")
    }
    static Texto(t, x, y, w, h, tam, col, f := "Segoe UI") {
        this.g.SetFont("s" tam " c" col " norm", f)
        return this.g.Add("Text", Format("x{} y{} w{} h{} BackgroundTrans", x, y, w, h), t)
    }
    static Casilla(y) {
        c := this.g.Add("CheckBox", "x28 y" y " w20 h22 Hidden")
        try DllCall("uxtheme\SetWindowTheme", "ptr", c.Hwnd, "str", "DarkMode_Explorer", "ptr", 0)
        t := this.Texto("", 52, y + 1, 390, 22, 10, "E8E8E8")
        t.OnEvent("Click", (*) => c.Value := !c.Value), t.OnEvent("DoubleClick", (*) => c.Value := !c.Value)
        return {c: c, t: t}
    }
    static Pon(q, t, v) {
        q.c.Visible := q.t.Visible := t != "", q.t.Value := t, q.c.Value := v
    }
    static Boton(x, fondo, col) {
        o := {v: (*) => 0, fondo: fondo, col: col, b: this.g.Add("Picture", "x" x " y294 w112 h34 Hidden Background202020")}
        o.b.OnEvent("Click", (*) => o.v.Call()), o.b.OnEvent("DoubleClick", (*) => o.v.Call())
        return o
    }
    static PonB(o, t, fn) {
        o.v := fn
        if (t != "")
            o.b.Value := "HBITMAP:" this.DibujaB(t, o.fondo, o.col)
        o.b.Visible := t != ""
        WinRedraw(this.g.Hwnd)
    }
    ; dibuja el botón redondeado con GDI+ al tamaño exacto de la pantalla
    static DibujaB(t, fondo, col) {
        static tok := 0
        if !tok {
            DllCall("LoadLibrary", "str", "gdiplus"), si := Buffer(24, 0), NumPut("uint", 1, si)
            DllCall("gdiplus\GdiplusStartup", "ptr*", &tok, "ptr", si, "ptr", 0)
        }
        e := A_ScreenDPI / 96, w := Round(112 * e), h := Round(34 * e), d := 12 * e
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bm := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bm, "ptr*", &gr := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", gr, "int", 4), DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4)
        DllCall("gdiplus\GdipGraphicsClear", "ptr", gr, "uint", 0xFF202020)
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &ca := 0)
        for q in [[0, 0, 180], [w - d, 0, 270], [w - d, h - d, 0], [0, h - d, 90]]
            DllCall("gdiplus\GdipAddPathArc", "ptr", ca, "float", q[1], "float", q[2], "float", d, "float", d, "float", q[3], "float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "ptr", ca)
        DllCall("gdiplus\GdipCreateSolidFill", "uint", Integer("0xFF" fondo), "ptr*", &b1 := 0), DllCall("gdiplus\GdipCreateSolidFill", "uint", Integer("0xFF" col), "ptr*", &b2 := 0)
        DllCall("gdiplus\GdipFillPath", "ptr", gr, "ptr", b1, "ptr", ca)
        fa := 0, est := 0
        if DllCall("gdiplus\GdipCreateFontFamilyFromName", "str", "Segoe UI Semibold", "ptr", 0, "ptr*", &fa)
            est := 1, DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &fa)
        DllCall("gdiplus\GdipCreateFont", "ptr", fa, "float", 13.5 * e, "int", est, "int", 2, "ptr*", &fu := 0)
        DllCall("gdiplus\GdipCreateStringFormat", "int", 0x1000, "int", 0, "ptr*", &fo := 0)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", fo, "int", 1), DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", fo, "int", 1)
        rc := Buffer(16), NumPut("float", 0, "float", -e / 2, "float", w, "float", h, rc)
        DllCall("gdiplus\GdipDrawString", "ptr", gr, "str", t, "int", -1, "ptr", fu, "ptr", rc, "ptr", fo, "ptr", b2)
        DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", bm, "ptr*", &hb := 0, "uint", 0xFF202020)
        DllCall("gdiplus\GdipDeleteFont", "ptr", fu), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", fa), DllCall("gdiplus\GdipDeleteStringFormat", "ptr", fo)
        DllCall("gdiplus\GdipDeleteBrush", "ptr", b1), DllCall("gdiplus\GdipDeleteBrush", "ptr", b2), DllCall("gdiplus\GdipDeletePath", "ptr", ca)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("gdiplus\GdipDisposeImage", "ptr", bm)
        return hb
    }
    static PantInicio() {
        this.av.Visible := this.pv.Visible := true
        a := this.anterior, n := a = "" ? 0 : VerCompare(VERSION, a)
        this.sub.Value := Tx("Versión ", "Version ") VERSION (a != "" && n ? Tx("   ·   instalada: ", "   ·   installed: ") a : "")
        this.men.Value := a = "" ? Tx("Se instala solo para tu usuario y no necesita permisos de administrador.", "It installs only for your user and doesn't need administrator rights.")
            : n > 0 ? Tx("Se va a actualizar. Tus ciudades y ajustes se conservan.", "It will be updated. Your cities and settings are kept.")
            : n = 0 ? Tx("Esta versión ya está instalada. Podés volver a instalarla o quitarla.", "This version is already installed. You can reinstall or remove it.")
            : Tx("Tenés instalada una versión más nueva que esta.", "You have a newer version installed than this one.")
        this.Pon(this.c1, Tx("Crear un acceso directo en el escritorio", "Create a desktop shortcut"), FileExist(ACCESO_ESCR) != "")
        this.PonB(this.pri, a = "" ? Tx("Instalar", "Install") : n > 0 ? Tx("Actualizar", "Update") : n = 0 ? Tx("Reinstalar", "Reinstall") : Tx("Instalar igual", "Install anyway"), (*) => this.Hace())
        if (a = "")
            this.PonB(this.sec, Tx("Cancelar", "Cancel"), (*) => ExitApp())
        else
            this.PonB(this.sec, Tx("Desinstalar", "Uninstall"), (*) => (this.quitar := true, this.PantQuitar()))
    }
    static PantQuitar() {
        this.av.Visible := this.pv.Visible := false
        this.sub.Value := Tx("Desinstalar", "Uninstall")
        this.men.Value := Tx("Se van a quitar el programa y sus accesos directos. Ya no vas a recibir avisos de lluvia.", "The program and its shortcuts will be removed. You won't get rain alerts anymore.")
        this.Pon(this.c1, Tx("Borrar también mis ciudades y ajustes", "Also delete my cities and settings"), 0)
        this.PonB(this.pri, Tx("Desinstalar", "Uninstall"), (*) => this.Hace()), this.PonB(this.sec, Tx("Cancelar", "Cancel"), (*) => ExitApp())
    }
    static AbreApp() {
        static abriendo := false
        if abriendo                                         ; evita abrirla dos veces con un doble clic
            return
        abriendo := true
        try Run('"' CARPETA "\" EXE '"', CARPETA)
        catch {
            abriendo := false, this.men.Value := Tx("No se pudo abrir. Probá desde el menú Inicio.", "Couldn't open it. Try from the Start menu.")
            return
        }
        ; el instalador le cede el foco y recién se cierra cuando el programa ya está adelante
        ; el que ya estaba en segundo plano es el que se muestra
        DllCall("AllowSetForegroundWindow", "int", -1)
        DetectHiddenWindows(false)
        if (h := WinWait("ahk_class AutoHotkeyGUI ahk_exe " EXE, , 8)) {
            WinActivate(h)
            WinWaitActive(h, , 2)
        }
        ExitApp()
    }
    static Hace() {
        this.av.Visible := this.pv.Visible := false
        q := this.quitar, op1 := this.c1.c.Value
        this.Pon(this.c1, "", 0), this.PonB(this.pri, "", (*) => 0), this.PonB(this.sec, "", (*) => 0)
        this.men.Value := q ? Tx("Desinstalando…", "Uninstalling…") : Tx("Instalando…", "Installing…"), this.barra.Value := 15, this.barra.Visible := true
        Sleep(150)
        try {
            if q
                Desinstala(op1)
            else
                Instala(op1)
        } catch Error as e {
            this.barra.Visible := false, this.men.Value := e.Message
            this.PonB(this.pri, Tx("Reintentar", "Try again"), (*) => this.Hace()), this.PonB(this.sec, Tx("Cerrar", "Close"), (*) => ExitApp())
            this.c1.c.Value := op1
            return
        }
        loop 17
            this.barra.Value := 15 + A_Index * 5, Sleep(15)
        this.barra.Visible := false
        if q
            this.sub.Value := Tx("Desinstalada", "Uninstalled"), this.men.Value := Tx("Listo, se quitó de tu equipo.", "Done, it was removed from your computer.")
        else {
            this.sub.Value := Tx("Versión ", "Version ") VERSION, this.men.Value := Tx("Listo. Ya podés abrir Tiempo BX.", "Done. You can open Tiempo BX now.")
            this.PonB(this.sec, Tx("Cerrar", "Close"), (*) => ExitApp()), this.PonB(this.pri, Tx("Abrir", "Open"), (*) => this.AbreApp())
            return
        }
        this.PonB(this.pri, Tx("Cerrar", "Close"), (*) => ExitApp())
    }
}
