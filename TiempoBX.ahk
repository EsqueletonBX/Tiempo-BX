;@Ahk2Exe-SetDescription Tiempo BX
;@Ahk2Exe-SetProductName Tiempo BX
;@Ahk2Exe-SetCompanyName EsqueletonBX
;@Ahk2Exe-SetCopyright © 2026 EsqueletonBX
;@Ahk2Exe-SetFileVersion 1.1.0
;@Ahk2Exe-SetProductVersion 1.1.0
;@Ahk2Exe-SetOrigFilename TiempoBX.exe

#Requires AutoHotkey v2.0
#SingleInstance Off
#DllLoad gdiplus
#DllLoad dwmapi
; ══════════════════════════════════════════════════════════════════
;  REPRODUCTOR MODERNO  ·  AutoHotkey v2.0.35
;  El tiempo con datos de Open-Meteo. Un solo archivo, sin librerías externas.
;  Temas: Mica · Mica Alt · Acrílico · Sólido · HyperGlass
;
;  Índice:  Gfx (dibujo) · Tema (colores y materiales) · Papel (vidrio) · Ed (campos) ·
;           Actualiza · Lengua · Json · Red · Geo · Cielo (dibujos del tiempo) · App
; ══════════════════════════════════════════════════════════════════
KeyHistory(0)
ListLines(0)
App.Start()
Critical("Off")

class Gfx {
    static hdc := 0, hbm := 0, viejo := 0, bmp := 0, g := 0, esc := 1
    static pinceles := Map(), lapices := Map(), fuentes := Map(), formatos := Map()
    static fam := Map(), iconos := Map(), letra := "Nítido"
    static x1 := -1e9, y1 := -1e9, x2 := 1e9, y2 := 1e9     ; zona que se está redibujando
    static Fuera(x, y, w, h) => x > this.x2 || y > this.y2 || x + w < this.x1 || y + h < this.y1
    static Zona(z := 0) {
        this.x1 := z ? z[1] : -1e9, this.y1 := z ? z[2] : -1e9, this.x2 := z ? z[1] + z[3] : 1e9, this.y2 := z ? z[2] + z[4] : 1e9
    }

    static Init() {
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &t := 0, "ptr", si, "ptr", 0)
        this.fam["n"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h)
        this.fam["s"] := this.Familia(["Segoe UI Semibold"], &h)
        this.fam["b"] := this.Familia(["Segoe UI Black"], &hb)       ; «extra negrita»
        this.fam["l"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h2)
        this.fam["m"] := this.Familia(["Cascadia Mono", "Consolas", "DejaVu Sans Mono", "Courier New"], &h2)
        this.negrita := !this.fam["s"]
        if this.negrita
            this.fam["s"] := this.fam["n"]
        SetTimer(ObjBindMethod(this, "Recorta"), -6000)    ; ya arrancó: lo que usó para abrirse se lo devuelve a Windows
    }
    ; Devuelve a Windows la memoria que el programa ya no está usando (la de arrancar, la de una pantalla que
    ; se cerró). No pierde nada: si vuelve a necesitar algo, Windows se lo da al instante
    static Recorta(*) => DllCall("psapi\EmptyWorkingSet", "ptr", -1)
    static Familia(lista, &hay) {
        for n in lista
            if !DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", n, "ptr", 0, "ptr*", &f := 0) && f {
                hay := true
                return f
            }
        hay := false
        if (lista.Length > 2)
            DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &f := 0)
        return lista.Length > 2 ? f : 0
    }
    static Lienzo(pw, ph) {
        if this.g {
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g), DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
            DllCall("SelectObject", "ptr", this.hdc, "ptr", this.viejo), DllCall("DeleteObject", "ptr", this.hbm)
            DllCall("DeleteDC", "ptr", this.hdc)
        }
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        this.hdc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        this.hbm := DllCall("CreateDIBSection", "ptr", this.hdc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        this.viejo := DllCall("SelectObject", "ptr", this.hdc, "ptr", this.hbm, "ptr")
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", pw, "int", ph, "int", pw * 4, "int", 0xE200B, "ptr", bits, "ptr*", &b := 0)
        this.bmp := b, this.w := pw, this.h := ph
        this.Contexto(b)
    }
    static Contexto(b) {
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", this.Suavizado())
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", g, "float", this.esc, "float", this.esc, "int", 0)
        this.g := g
    }
    ; ¿el botón principal del mouse está apretado ahora mismo? Pregunta al mouse directamente:
    ; GetKeyState contesta según el último aviso leído, y si el de «soltó» se perdió, sigue diciendo que sí
    static BotonAbajo() => DllCall("GetAsyncKeyState", "int", DllCall("GetSystemMetrics", "int", 23) ? 2 : 1, "short") < 0
    static Seccion(pw, ph, &hb, &bits) {                    ; superficie de 32 bits con su propio DC
        bi := Buffer(40, 0), NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        hb := DllCall("CreateDIBSection", "ptr", dc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        DllCall("SelectObject", "ptr", dc, "ptr", hb)
        return dc
    }
    ; copia directa de una zona entre el lienzo y otra superficie (guarda = del lienzo hacia afuera)
    static Trae(dc, z, guarda := false) {
        DllCall("gdiplus\GdipFlush", "ptr", this.g, "int", 1), k := this.esc
        x := Max(0, Floor(z[1] * k)), y := Max(0, Floor(z[2] * k)), w := Min(this.w, Ceil((z[1] + z[3]) * k)) - x, h := Min(this.h, Ceil((z[2] + z[4]) * k)) - y
        DllCall("BitBlt", "ptr", guarda ? dc : this.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", guarda ? this.hdc : dc, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("GdiFlush")
    }
    ; 5: ClearType, el más nítido, solo sobre fondo opaco · 3: ajustado a los píxeles · 4: suave
    static Suavizado() => this.letra = "Suave" ? 4 : Tema.opaco ? 5 : 3
    static Limpia(c) => DllCall("gdiplus\GdipGraphicsClear", "ptr", this.g, "uint", c)
    static Pincel(c) {
        if this.pinceles.Has(c)
            return this.pinceles[c]
        if (this.pinceles.Count > 400) {
            for , p in this.pinceles
                DllCall("gdiplus\GdipDeleteBrush", "ptr", p)
            this.pinceles.Clear()
        }
        DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &p := 0)
        return this.pinceles[c] := p
    }
    static Lapiz(c, t) {
        k := c "|" t
        if this.lapices.Has(k)
            return this.lapices[k]
        if (this.lapices.Count > 400) {
            for , p in this.lapices
                DllCall("gdiplus\GdipDeletePen", "ptr", p)
            this.lapices.Clear()
        }
        DllCall("gdiplus\GdipCreatePen1", "uint", c, "float", t, "int", 2, "ptr*", &p := 0)
        DllCall("gdiplus\GdipSetPenLineCap197819", "ptr", p, "int", 2, "int", 2, "int", 0)
        DllCall("gdiplus\GdipSetPenLineJoin", "ptr", p, "int", 2)
        return this.lapices[k] := p
    }
    static Camino(x, y, w, h, r) {
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &p := 0)
        if (Tema.redondo && r >= 4 && r <= 7)               ; controles más redondos; el borde de la ventana (8, o 7,4 con el grosor) queda
            r *= 1.75                                       ; igual, para que coincida con la esquina que pone Windows
        r := Min(r, w / 2, h / 2)
        if (r <= 0)
            DllCall("gdiplus\GdipAddPathRectangle", "ptr", p, "float", x, "float", y, "float", w, "float", h)
        else {
            d := r * 2
            for q in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
                DllCall("gdiplus\GdipAddPathArc", "ptr", p, "float", q[1], "float", q[2], "float", d, "float", d, "float", q[3], "float", 90)
            DllCall("gdiplus\GdipClosePathFigure", "ptr", p)
        }
        return p
    }
    static Caja(x, y, w, h, r, c) {
        if (w <= 0 || h <= 0 || !(c >> 24) || this.Fuera(x, y, w, h))
            return
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", this.Pincel(c), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    static Borde(x, y, w, h, r, c, t := 1) {
        if this.Fuera(x, y, w, h)
            return
        p := this.Camino(x + t / 2, y + t / 2, w - t, h - t, r - t / 2)
        if (Tema.redondo && c = Tema.P.borde && h > 8) {    ; borde de vidrio: más claro arriba, casi nada abajo
            d := Tema.P.oscuro
            DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", this.RectF(x, y - 1, w, h + 2), "uint", d ? 0x4CFFFFFF : 0xE6FFFFFF, "uint", d ? 0x0CFFFFFF : 0x26FFFFFF, "int", 1, "int", 0, "ptr*", &b := 0)
            DllCall("gdiplus\GdipCreatePen2", "ptr", b, "float", t, "int", 2, "ptr*", &pn := 0)
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", pn, "ptr", p)
            DllCall("gdiplus\GdipDeletePen", "ptr", pn), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
        } else
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    ; degradado lineal vertical (vert) u horizontal
    static Degrade(x, y, w, h, r, c1, c2, modo := 1) {
        rc := this.RectF(x - 1, y - 1, w + 2, h + 2)
        DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", rc, "uint", c1, "uint", c2, "int", modo, "int", 0, "ptr*", &b := 0)
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", b, "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
    }
    static RectF(x, y, w, h) {
        b := Buffer(16), NumPut("float", x, "float", y, "float", w, "float", h, b)
        return b
    }
    static Linea(x1, y1, x2, y2, c, t := 1) => DllCall("gdiplus\GdipDrawLine", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", x1, "float", y1, "float", x2, "float", y2)
    static Curva(pts, c, t) {                       ; pts: [x1, y1, x2, y2, ...]
        n := pts.Length // 2
        if (n < 2)
            return
        b := Buffer(n * 8)
        for v in pts
            NumPut("float", v, b, (A_Index - 1) * 4)
        DllCall("gdiplus\GdipDrawLines", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", b, "int", n)
    }
    static Punto(cx, cy, r, c) => DllCall("gdiplus\GdipFillEllipse", "ptr", this.g, "ptr", this.Pincel(c)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    static Aro(cx, cy, r, c, t) => DllCall("gdiplus\GdipDrawEllipse", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    ; lo que cae fuera del recorte ni se intenta dibujar
    static Plano(x, y, w, h, c) {                           ; rectángulo sin redondear, el más rápido
        if !this.Fuera(x, y, w, h)
            DllCall("gdiplus\GdipFillRectangle", "ptr", this.g, "ptr", this.Pincel(c), "float", x, "float", y, "float", w, "float", h)
    }
    static Poli(pts, c) {                                   ; figura rellena
        b := Buffer(pts.Length * 4)
        for v in pts
            NumPut("float", v, b, (A_Index - 1) * 4)
        DllCall("gdiplus\GdipFillPolygon", "ptr", this.g, "ptr", this.Pincel(c), "ptr", b, "int", pts.Length // 2, "int", 0)
    }
    static Recorte(x, y, w, h) => (this.x1 := x, this.y1 := y, this.x2 := x + w, this.y2 := y + h, DllCall("gdiplus\GdipSetClipRect", "ptr", this.g, "float", x, "float", y, "float", w, "float", h, "int", 0))
    static SinRecorte() => (this.Zona(), DllCall("gdiplus\GdipResetClip", "ptr", this.g))

    static grueso := false, letraTam := 1, peso := 1        ; «letra más gruesa», su grosor y «tamaño de la letra»: solo el texto de los menús y botones
    static Fuente(tam, f) {
        ui := f = "n" || f = "s" || f = "l", g := ui && this.grueso, tam := ui ? tam * this.letraTam : tam, k := tam "|" f "|" (g ? this.peso : 0)
        if this.fuentes.Has(k)
            return this.fuentes[k]
        ; grosor: 1 semi negrita · 2 negrita · 3 extra negrita (Segoe UI Black; si no está, negrita)
        fa := this.fam[f], es := f = "s" && this.negrita ? 1 : 0
        if (g && this.peso = 3 && this.fam["b"])
            fa := this.fam["b"], es := 0
        else if (g && (f = "s" || this.peso = 2))
            fa := f = "s" ? this.fam["s"] : this.fam["n"], es := 1
        else if g
            fa := this.fam["s"], es := this.negrita ? 1 : 0
        DllCall("gdiplus\GdipCreateFont", "ptr", fa, "float", tam, "int", es, "int", 2, "ptr*", &h := 0)
        return this.fuentes[k] := h
    }
    static Formato(al, corta) {
        k := al * 2 + corta
        if this.formatos.Has(k)
            return this.formatos[k]
        DllCall("gdiplus\GdipStringFormatGetGenericTypographic", "ptr*", &g := 0)
        DllCall("gdiplus\GdipCloneStringFormat", "ptr", g, "ptr*", &f := 0)
        DllCall("gdiplus\GdipSetStringFormatFlags", "ptr", f, "int", 0x5804)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", f, "int", al)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", f, "int", 1)
        DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", f, "int", corta ? 3 : 0)
        return this.formatos[k] := f
    }
    ; al: 0 izquierda, 1 centro, 2 derecha.  f: n normal, s seminegrita, l grande, m monoespaciada
    static Texto(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) => this.TextoC(Tr(t), x, y, w, h, tam, c, al, f, corta)
    static TextoC(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) {
        if (t = "" || this.Fuera(x, y, w, h))
            return
        DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(x, y, w, h), "ptr", this.Formato(al, corta), "ptr", this.Pincel(c))
    }
    static Mide(t, tam, f := "n") => this.MideC(Tr(t), tam, f)
    static MideC(t, tam, f := "n") {
        if (t = "")
            return 0
        r := Buffer(16, 0)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(0, 0, 0, 0), "ptr", this.Formato(0, false), "ptr", r, "ptr", 0, "ptr", 0)
        return NumGet(r, 8, "float")
    }

    ; ── Iconos de línea en una grilla de 24×24 ─────────────────────────
    ; P polilínea · C círculo · D punto · R rectángulo redondeado · A arco
    static dib := Map(
        "sol", "C 12 12 4|P 12 2.5 12 4.5|P 12 19.5 12 21.5|P 2.5 12 4.5 12|P 19.5 12 21.5 12|P 5.3 5.3 6.7 6.7|P 17.3 17.3 18.7 18.7|P 5.3 18.7 6.7 17.3|P 17.3 6.7 18.7 5.3",
        "hoja", "P 5 19 5 14 7 9 12 6 19 5 18 12 15 17 10 19 5 19|P 5 19 13 11",
        "pin", "P 12 21 6.5 14 5.5 11 6 8 8 5.5 12 4 16 5.5 18 8 18.5 11 17.5 14 12 21|C 12 10.5 2.5",
        "actualizar", "P 19 12 18 15.5 15.5 18.3 12 19 8.5 18.3 6 16 5 12 6 8.5 8.5 6 12 5 15.5 5.8 18 8|P 18.5 3.5 18 8 13.5 8",
        "viento", "P 3 9 14 9 16.5 8 17 5.5 15 4 13 5|P 3 13 18 13 20.5 14 21 16.5 19 18.5 17 17.5|P 3 17 10 17",
        "gota", "P 12 3.5 7.5 10 6 13.5 6.5 16.5 9 19.5 12 20.5 15 19.5 17.5 16.5 18 13.5 16.5 10 12 3.5",
        "paraguas", "P 3 12 4.5 8 8 5 12 4 16 5 19.5 8 21 12 3 12|P 12 12 12 18.5 13 20 14.5 20 15.5 18.5",
        "presion", "C 12 12 8.5|P 12 12 15.5 8.5",
        "nube", "P 7 18 4.5 17 3.5 14.5 4.5 12 7 11 8 8 11 6 14.5 6.5 16.5 9 19 9.5 20.5 12 20.5 15 19 17.5 17 18 7 18",
        "amanece", "P 3 18 21 18|P 7 18 7.5 15.5 9.5 13.5 12 13 14.5 13.5 16.5 15.5 17 18|P 12 4 12 9|P 9.5 6.5 12 4 14.5 6.5",
        "ajus", "P 3 7 13 7|P 19 7 21 7|C 16 7 2.6|P 3 17 5 17|P 11 17 21 17|C 8 17 2.6",
        "min", "P 5 12 19 12",
        "maxi", "R 5 5 14 14 2",
        "rest", "R 4 8 12 12 2|P 9 4.5 17.5 4.5 19.5 6.5 19.5 15",
        "cerrar", "P 6 6 18 18|P 18 6 6 18",
        "ok", "P 4 12.5 9.5 18 20 6.5",
        "abajo", "P 7 9.5 12 14.5 17 9.5",
        "combo", "P 8 9 12 5 16 9|P 8 15 12 19 16 15",
        "lupa", "C 10.5 10.5 6.5|P 15.5 15.5 21 21",
        "orden", "P 4 6 20 6|P 4 12 15 12|P 4 18 10 18",
        "mic", "R 8.5 2.5 7 12 3.5|P 5 11 5.4 13.6 7 16 9.5 17.6 12 18 14.5 17.6 17 16 18.6 13.6 19 11|P 12 18 12 21.5",
        "pc", "P 3 9.5 6.5 9.5 11.5 5 11.5 19 6.5 14.5 3 14.5 3 9.5|P 15 9 16.3 10.4 16.6 12 16.3 13.6 15 15|P 17.8 6 20 8.8 20.6 12 20 15.2 17.8 18",
        "mudo", "P 3 9.5 6.5 9.5 11.5 5 11.5 19 6.5 14.5 3 14.5 3 9.5|P 15.5 9.5 20.5 14.5|P 20.5 9.5 15.5 14.5",
        "dos", "R 4 2.5 6 10 3|P 1.5 9.5 2.2 12.5 4.4 14.6 7 15.2 9.6 14.6 11.8 12.5 12.5 9.5|P 7 15.2 7 19|P 14 14.5 16 14.5 19 12 19 21 16 18.5 14 18.5 14 14.5|P 21.4 14.4 22.2 16.5 21.4 18.6",
        "marca", "P 6 21 6 4|P 6 4.5 18 4.5 15 8.8 18 13 6 13",
        "tijera", "C 6 6.5 2.8|C 6 17.5 2.8|P 8.3 8.2 20 17.5|P 8.3 15.8 20 6.5",
        "copiar", "R 8 8 12 12.5 2|P 5.5 15.5 4 15.5 4 4 15.5 4 15.5 5.5",
        "carpeta", "P 3 6 3 19 21 19 21 8 11.5 8 9.5 5.5 3 5.5 3 7",
        "borrar", "P 4 6.5 20 6.5|P 9 6.5 9.5 3.8 14.5 3.8 15 6.5|P 6 6.5 7 20.5 17 20.5 18 6.5|P 10 10.5 10.3 16.8|P 14 10.5 13.7 16.8",
        "puntos", "D 5 12 1.7|D 12 12 1.7|D 19 12 1.7",
        "lapiz", "P 4 20 5 15.5 16 4.5 19.5 8 8.5 19 4 20|P 13.8 6.8 17.2 10.2",
        "atras", "P 12 6 6 12 12 18|P 19 6 13 12 19 18",
        "adelante", "P 12 6 18 12 12 18|P 5 6 11 12 5 18",
        "ant", "P 6 5 6 19|P 18 5.5 9.5 12 18 18.5 18 5.5",
        "sig", "P 18 5 18 19|P 6 5.5 14.5 12 6 18.5 6 5.5")
    static Imagen(im, x, y, w, h, r := 0) {                 ; cubre el rectángulo sin deformarse (recorta lo que sobra)
        if (!im || this.Fuera(x, y, w, h))
            return
        iw := ih := 0
        DllCall("gdiplus\GdipGetImageWidth", "ptr", im, "uint*", &iw), DllCall("gdiplus\GdipGetImageHeight", "ptr", im, "uint*", &ih)
        if (!iw || !ih)
            return
        k := Max(w / iw, h / ih), sw := w / k, sh := h / k, sx := (iw - sw) / 2, sy := (ih - sh) / 2, rg := 0
        if r {
            DllCall("gdiplus\GdipCreateRegion", "ptr*", &rg), DllCall("gdiplus\GdipGetClip", "ptr", this.g, "ptr", rg)
            p := this.Camino(x, y, w, h, r), DllCall("gdiplus\GdipSetClipPath", "ptr", this.g, "ptr", p, "int", 1), DllCall("gdiplus\GdipDeletePath", "ptr", p)
        }
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", this.g, "int", 7)
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", this.g, "ptr", im, "float", x, "float", y, "float", w, "float", h, "float", sx, "float", sy, "float", sw, "float", sh, "int", 2, "ptr", 0, "ptr", 0, "ptr", 0)
        if rg
            DllCall("gdiplus\GdipSetClipRegion", "ptr", this.g, "ptr", rg, "int", 0), DllCall("gdiplus\GdipDeleteRegion", "ptr", rg)
    }
    static Icono(n, x, y, tam, c, t := 1.6) {
        if this.Fuera(x, y, tam, tam)
            return
        if !this.iconos.Has(n) {
            r := []
            loop parse this.dib[n], "|"
                r.Push(StrSplit(A_LoopField, " "))
            this.iconos[n] := r
        }
        k := tam / 24
        for q in this.iconos[n]
            switch q[1] {
                case "P":
                    pts := []
                    loop q.Length - 1
                        pts.Push((A_Index & 1 ? x : y) + q[A_Index + 1] * k)
                    this.Curva(pts, c, t)
                case "C": this.Aro(x + q[2] * k, y + q[3] * k, q[4] * k, c, t)
                case "D": this.Punto(x + q[2] * k, y + q[3] * k, q[4] * k, c)
                case "R":
                    p := this.Camino(x + q[2] * k, y + q[3] * k, q[4] * k, q[5] * k, q[6] * k)
                    DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
                    DllCall("gdiplus\GdipDeletePath", "ptr", p)
            }
    }
}

; ══════════════════════════ TEMA Y MATERIALES ═════════════════════════
class Tema {
    static materiales := ["Mica", "Mica Alt", "Acrílico", "Sólido", "HyperGlass"]
    static material := "Acrílico", modo := "Sistema", acento := "Sistema"
    static colores := Map("Celeste", [0x60CDFF, 0x005FB8], "Menta", [0x6CD9B0, 0x0B7A55], "Violeta", [0xC4A7FF, 0x6B3FC4]
        , "Rosa", [0xFF9CC8, 0xB8306F], "Naranja", [0xFFB26B, 0xB0530A], "Rojo", [0xFF99A4, 0xC42B1C], "Amarillo", [0xF9D65C, 0x7A5C00]
        , "Azul", [0x78BEE8, 0x1E6FA6], "Índigo", [0x8E9BF0, 0x3F4FB0], "Púrpura", [0x9C74FC, 0x5B2FC9], "Rubí", [0xEC494E, 0xB3262B]     ; los de cada programa (como en la página)
        , "Mandarina", [0xF88B40, 0xB04E05], "Ámbar", [0xF0B33B, 0x8A5A00], "Verde", [0x70D562, 0x2B7A1F])
    static ordenCol := ["Sistema", "Celeste", "Azul", "Índigo", "Púrpura", "Violeta", "Rosa", "Rubí", "Rojo", "Mandarina", "Naranja", "Ámbar", "Amarillo", "Verde", "Menta"]
    static P := {}, opaco := false, falso := false, motor := "Automático", falla := false, intens := "Normal", plano := false, tono := "Predeterminado", tonos := ["Predeterminado", "Grafito"]
    ; HyperGlass: los mismos ajustes que rustyfiles, de 0 a 100
    static vivo := true, escarcha := 52, tinte := 50, refraccion := 67, saturacion := 62, capa := 50, refMax := true, congela := true, vidrioWin := true, redondo := false
    ; los mismos valores de fábrica que rustyfiles
    static vidrioD := Map("escarcha", 52, "tinte", 50, "refraccion", 67, "saturacion", 62, "capa", 50), vidrioL := Map("vivo", 1, "refMax", 1, "congela", 1, "vidrioWin", 1)
    static LeeVidrio(L) {                                   ; L: (clave, valor si no está) => valor guardado
        for k, d in this.vidrioD
            try this.%k% := Max(0, Min(100, Integer(L(k, d))))
        for k, d in this.vidrioL
            this.%k% := L(k, d) = 1
    }
    static GuardaVidrio(d) {                                ; agrega al mapa de config lo del vidrio
        for k in this.vidrioD
            d[k] := this.%k%
        for k in this.vidrioL
            d[k] := this.%k% ? 1 : 0
    }

    static Col(rgb, a) => (Round(a * 255) << 24) | rgb
    static Mezcla(c1, c2, t) {
        r := 0
        for sh in [24, 16, 8, 0]
            a := c1 >> sh & 255, b := c2 >> sh & 255, r |= Round(a + (b - a) * t) << sh
        return r
    }
    static EsOscuro() {
        if (this.modo != "Sistema")
            return this.modo = "Oscuro"
        return !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 0)
    }
    static Acentos() {
        if (this.acento != "Sistema")
            return this.colores[this.acento]
        try {
            h := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent", "AccentPalette")
            if (StrLen(h) >= 40)
                return [Integer("0x" SubStr(h, 9, 6)), Integer("0x" SubStr(h, 33, 6))]
        }
        return this.colores["Celeste"]
    }
    static Arma() {
        d := this.EsOscuro(), ac := this.Acentos()[d ? 1 : 2]
        C := ObjBindMethod(this, "Col"), t := d ? 0xFFFFFF : 0
        vidrio := this.material = "HyperGlass"
        this.redondo := vidrio && !this.plano               ; HyperGlass: controles más redondos y con borde de vidrio
        lum := (0.299 * (ac >> 16 & 255) + 0.587 * (ac >> 8 & 255) + 0.114 * (ac & 255))
        it := this.intens = "Más transparente" ? 0.55 : this.intens = "Más opaco" ? 1.6 : 1
        cp := this.capa / 100
        ; tonos lisos oscuros: ventana, panel y menús. Los mismos que usa rustyfiles cuando Windows no muestra la transparencia
        liso := this.tono = "Grafito" ? [0xFF202226, 0xFF1A1C1F, 0xFF2A2C2F] : this.plano && this.material = "Acrílico" ? [0xFF2D2D2D, 0xFF222222, 0xFF2F2F2F] : [0xFF202020, 0xFF1B1B1B, 0xFF2C2C2C]
        this.P := {
            oscuro: d,
            fondo: this.plano ? (d ? liso[1] : 0xFFEEF1F5) : C(d ? (this.tono = "Grafito" ? 0x202226 : 0x202020) : 0xF3F3F3, Min(0.95, it * (vidrio ? (this.win ? this.tinte / 100 * 0.4 : (d ? 0.32 : 0.44) * this.capa / 100) : d ? 0.40 : 0.30))),
            panel: this.plano ? (d ? liso[2] : 0xFFFAFBFD) : C(d ? 0x141414 : 0xFFFFFF, Min(0.95, it * (vidrio ? 0.80 * this.capa / 100 : d ? 0.45 : 0.50))),
            hoja: d ? liso[2] : 0xFFFBFCFD,
            tarjeta: d ? liso[3] : 0xFFF9F9F9,
            borde: C(t, d ? 0.08 : 0.09), divisor: C(t, 0.07),
            texto: C(t, d ? 0.97 : 0.92), texto2: C(t, d ? 0.82 : 0.70), texto3: C(t, d ? 0.60 : 0.55),
            sobre: C(t, d ? 0.07 : 0.045), aprieta: C(t, d ? 0.12 : 0.08), sel: C(t, d ? 0.09 : 0.065),
            ; HyperGlass: la capa de superficie decide cuánto tapan el vidrio las tarjetas, los botones y los campos
            num: vidrio && !this.plano ? (d ? C(0x3C3C3C, 0.08 + cp * 0.72) : C(0xFFFFFF, 0.25 + cp * 0.65)) : d ? C(0xFFFFFF, 0.085) : C(0xFFFFFF, 0.78),
            fun: vidrio && !this.plano ? (d ? C(0x2C2C2C, cp * 0.75) : C(0xFFFFFF, 0.10 + cp * 0.70)) : d ? C(0xFFFFFF, 0.042) : C(0xFFFFFF, 0.40),
            campo: vidrio && !this.plano ? (d ? C(0x161616, 0.10 + cp * 0.65) : C(0xFFFFFF, 0.30 + cp * 0.60)) : d ? C(0, 0.24) : C(0xFFFFFF, 0.75),
            acento: C(ac, 1), acento2: C(ac, d ? 0.20 : 0.14), acSel: C(ac, 0.35),
            enAcento: lum > 145 ? C(0, 0.90) : 0xFFFFFFFF, peligro: d ? 0xFFFF99A4 : 0xFFC42B1C
        }
    }
    static Dwm(h, atr, v) {
        try return DllCall("dwmapi\DwmSetWindowAttribute", "ptr", h, "int", atr, "uint*", v, "int", 4, "int")
        return -1
    }
    static win := false, porque := "", velo := false, opacoBase := false
    static UsaWindows() => this.material = "HyperGlass" && this.win
    static SinTransp() => !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1)
    static Aplica(h) {
        comp := Integer(StrSplit(A_OSVersion, ".")[3]), m := this.material
        ; Igual que RustyFiles: si Windows no muestra transparencias, todos menos HyperGlass usan el mismo tono liso
        this.plano := m = "Sólido" || m != "HyperGlass" && this.motor = "Automático" && (this.falla || this.SinTransp() || comp < (m = "Acrílico" ? 22621 : 22000))
        if (m = "Acrílico" && this.motor = "Automático")   ; en Automático el acrílico queda en un gris liso, sin nada atrás
            this.plano := true
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows, con la placa de video. En Windows 11 22H2
        ; o más nuevo, su acrílico; antes, el de Windows 10 si este programa lo tiene. Si no, el vidrio propio
        this.win := m = "HyperGlass" && this.vidrioWin && this.motor != "Fondo de pantalla" && !this.SinTransp() && (comp >= 22621 || comp >= 17134 && this.HasMethod("Compo"))
        this.porque := !this.vidrioWin ? "" : this.win ? (comp >= 22621 ? "Acrílico de Windows 11 (compilación " comp ")" : "Acrílico de Windows 10 (compilación " comp ")")
            : this.SinTransp() ? "Los efectos de transparencia de Windows están apagados: se usa el propio"
            : this.motor = "Fondo de pantalla" ? "El origen del efecto es el fondo de pantalla: se usa el propio"
            : "Esta versión de Windows (compilación " comp ") no lo tiene: se usa el propio"
        this.Arma(), d := this.P.oscuro
        this.Dwm(h, 20, d), this.Dwm(h, 33, 2)              ; barra oscura, esquinas redondeadas
        this.Dwm(h, 35, 0xFFFFFFFE)                         ; sin el color de acento de Windows en la franja del título
        this.Dwm(h, 34, m = "HyperGlass" ? 0xFFFFFFFE : 0xFFFFFFFF)     ; HyperGlass: sin el borde fino de Windows, el programa dibuja el suyo
        this.opaco := this.plano
        tipo := m = "Mica" ? 2 : m = "Acrílico" ? 3 : m = "Mica Alt" ? 4 : 1
        entera := false
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows (con la placa de video). Si Windows
        ; no muestra transparencias, o es muy viejo, usa el vidrio propio
        this.falso := m != "Sólido" && (this.motor = "Fondo de pantalla" || m = "HyperGlass" && !this.win)
        if (this.falso || this.plano)
            tipo := 0, m := ""
        if (this.win && comp >= 22621)                      ; Windows 11: su propio acrílico, detrás de toda la ventana
            this.Dwm(h, 38, 3), entera := true
        else if (tipo > 1 && comp >= 22621)                      ; Windows 11 22H2 o posterior
            this.Dwm(h, 38, tipo), entera := true
        else {
            if (comp >= 22621)
                this.Dwm(h, 38, 1)
            if (comp >= 22000)
                this.Dwm(h, 1029, tipo = 2 || tipo = 4)
            if (comp >= 22000 && (tipo = 2 || tipo = 4))
                entera := true
            else
                this.opaco := !this.falso                   ; Windows sin este material: fondo sólido
        }
        this.entera := entera, this.opacoBase := this.opaco
        if (entera && this.velo)
            this.opaco := true
        this.Margen(h)
        DllCall("SendMessageW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1)     ; activa: si no, Windows pinta el material gris liso
        if (h = App.hwnd)
            Papel.Afinidad(h), App.PonPincel()
    }
    static entera := false
    static Margen(h) {                                      ; el material de Windows va detrás de toda la ventana (menos con el velo)
        mg := Buffer(16, 0)
        loop 4
            NumPut("int", this.entera && !this.velo ? -1 : A_Index = 3 ? 1 : 0, mg, (A_Index - 1) * 4)
        try DllCall("dwmapi\DwmExtendFrameIntoClientArea", "ptr", h, "ptr", mg)
    }
}

; ══════════════════════════ FONDO BORROSO PROPIO ══════════════════════
class Papel {
    static bmp := 0, clave := "", mon := [0, 0, 1, 1]
    static Ruta() {
        a := A_AppData "\Microsoft\Windows\Themes\TranscodedWallpaper"
        if FileExist(a)
            return a
        b := Buffer(1040, 0), DllCall("SystemParametersInfoW", "uint", 0x73, "uint", 520, "ptr", b, "uint", 0)
        return StrGet(b)
    }
    static Prepara(h) {                                     ; una copia chica y borrosa del fondo, del tamaño del monitor / 4
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        x := NumGet(mi, 4, "int"), y := NumGet(mi, 8, "int"), w := NumGet(mi, 12, "int") - x, al := NumGet(mi, 16, "int") - y
        k := x "|" y "|" w "|" al "|" Tema.material
        if (k = this.clave)
            return
        if this.bmp
            DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
        this.clave := k, this.mon := [x, y, w, al], im := 0, f := Tema.material = "HyperGlass" ? 14 : Tema.material = "Acrílico" ? 28 : 60
        sw := Max(4, w // f), sh := Max(4, al // f)
        ch := this.Nuevo(sw, sh, &g)
        c := DllCall("GetSysColor", "int", 1, "uint")
        DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", 0xFF000000 | (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255)
        if ((r := this.Ruta()) != "" && FileExist(r) && !DllCall("gdiplus\GdipCreateBitmapFromFile", "wstr", r, "ptr*", &im) && im) {
            DllCall("gdiplus\GdipGetImageWidth", "ptr", im, "uint*", &iw := 0), DllCall("gdiplus\GdipGetImageHeight", "ptr", im, "uint*", &ih := 0)
            e := Max(sw / iw, sh / ih)                      ; ajuste «Rellenar»
            this.Copia(g, im, (sw - iw * e) / 2, (sh - ih * e) / 2, iw * e, ih * e, 0, 0, iw, ih)
            DllCall("gdiplus\GdipDisposeImage", "ptr", im)
        }
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
        this.bmp := this.Nuevo(w // 4, al // 4, &g), this.Copia(g, ch, 0, 0, w // 4, al // 4, 0, 0, sw, sh)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", ch)
    }
    static Nuevo(w, h, &g) {
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0xE200B, "ptr", 0, "ptr*", &b := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        return b
    }
    static Copia(g, im, x, y, w, h, sx, sy, sw, sh) {
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0), DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", im, "float", x, "float", y, "float", w, "float", h
            , "float", sx, "float", sy, "float", sw, "float", sh, "int", 2, "ptr", a, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", a)
    }
    static hdc := 0, hbm := 0, jdc := 0, jbm := 0, jw := 0, jh := 0, lista := ""
    static Monitor(h) {
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        return NumGet(mi, 4, "int") "|" NumGet(mi, 8, "int") "|" NumGet(mi, 12, "int") "|" NumGet(mi, 16, "int")
    }
    static Completa() {                                     ; el fondo borroso y teñido, a tamaño real
        if this.Vivo() {                                    ; HyperGlass en vivo: lo de atrás se copia de la pantalla
            this.mon := StrSplit(this.Monitor(App.hwnd), "|"), this.mon[3] -= this.mon[1], this.mon[4] -= this.mon[2]
            if this.hdc
                DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
            this.hdc := Gfx.Seccion(this.mon[3], this.mon[4], &hb, &bits), this.hbm := hb, this.hbits := bits
            ; hasta que llegue la primera copia: el tono del tema, no negro
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", this.mon[3], "int", this.mon[4], "int", this.mon[3] * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
            DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
            DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", Tema.P.oscuro ? 0xFF1C1C1C : 0xFFF3F3F3)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
            this.clave := "vivo", this.reg := "", this.kPrev := ""
            return
        }
        this.Prepara(App.hwnd), w := this.mon[3], h := this.mon[4]
        if this.hdc
            DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
        this.hdc := Gfx.Seccion(w, h, &hb, &bits), this.hbm := hb, this.hbits := bits
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", w * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 3), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        this.Copia(g, this.bmp, 0, 0, w, h, 0, 0, w // 4, h // 4)
        d := Tema.P.oscuro, m := Tema.material
        q := m = "Mica" ? [0x202020, 0.62, 0xF3F3F3, 0.66] : m = "Mica Alt" ? [0x101010, 0.42, 0xDADADA, 0.55] : m = "Acrílico" ? [0x2C2C2C, 0.28, 0xFCFCFC, 0.36] : [0x101010, 0.05, 0xFFFFFF, 0.08]
        DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", Gfx.Pincel(Tema.Col(q[d ? 1 : 3], q[d ? 2 : 4])), "float", 0, "float", 0, "float", w, "float", h)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
    }
    ; px, py: posición en pantalla para la que se arma (si no, la actual)
    static Junta(x, y, w, h, px := "", py := "") {          ; fondo + interfaz de una zona. Devuelve el DC listo para mostrar
        Critical
        if (this.ocupado || this.juntando) && this.jdc      ; se metió en el medio de otra: usa lo que ya está armado
            return this.jdc
        this.juntando := true
        try
            return this.Junta2(x, y, w, h, px, py)
        finally
            this.juntando := false
    }
    static juntando := false
    static Junta2(x, y, w, h, px, py) {
        k := this.Llave(App.hwnd)
        if (k != this.lista || this.clave = "")
            this.Completa(), this.lista := k
        if (this.jw != Gfx.w || this.jh != Gfx.h) {
            if this.jdc
                DllCall("DeleteDC", "ptr", this.jdc), DllCall("DeleteObject", "ptr", this.jbm)
            this.jdc := Gfx.Seccion(Gfx.w, Gfx.h, &hb, &bits), this.jbm := hb, this.jw := Gfx.w, this.jh := Gfx.h
        }
        if (px = "")
            b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", App.hwnd, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Vivo() && !this.moviendo && this.reg != px "|" py "|" Gfx.w "|" Gfx.h "|" this.Ajustes())
            this.Captura(px, py)
        sx := px - this.mon[1] + x, sy := py - this.mon[2] + y
        if (sx < 0 || sy < 0 || sx + w > this.mon[3] || sy + h > this.mon[4])
            DllCall("PatBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x42)
        DllCall("BitBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", this.hdc, "int", sx, "int", sy, "uint", 0xCC0020)
        DllCall("gdi32\GdiAlphaBlend", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x01FF0000)
        return this.jdc
    }
    ; ── HyperGlass en vivo: copia lo que hay detrás de la ventana (íconos y otras ventanas) ──
    ; La ventana se excluye de las capturas de pantalla, así la copia muestra lo que tapa.
    static hbits := 0, reg := "", kPrev := "", fVive := 0, fuente := 0
    static cdc := 0, cbm := 0, cw := 0, ch := 0, sdc := 0, sbm := 0, sbits := 0, sAw := 0, sAh := 0, tdc := 0, tbm := 0, prev := Buffer(0), ocupado := false
    static vivoOk := Integer(StrSplit(A_OSVersion, ".")[3]) >= 19041          ; Windows 10 2004 o posterior
    static Llave(h) => this.Monitor(h) "|" Tema.material "|" Tema.P.oscuro "|" (this.Vivo() ? 1 : 0)      ; si cambia, hay que rehacer el fondo
    static Vivo() => this.vivoOk && Tema.vivo && Tema.falso && Tema.material = "HyperGlass"
    ; Para copiar lo de atrás, la ventana se saca de las capturas (afinidad). Solo se hace mientras
    ; el vidrio se está actualizando: si la ventana no está al frente, o justo antes de una captura
    ; de pantalla (Win+Mayús+S o Impr Pant), se vuelve a mostrar con la última imagen del vidrio.
    static afin := false, afinT := 0, pausa := 0, conTeclas := false      ; ojo: «teclas» chocaría con el método Teclas
    static PonAfin(h, on) {
        if (on = this.afin)
            return true
        if this.fuente                                      ; pruebas: no hace falta sacarla de las capturas
            return (this.afin := on, true)
        if !DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", on ? 0x11 : 0) {
            if on
                this.vivoOk := false                        ; este Windows no lo deja: queda el fondo de pantalla
            return false
        }
        this.afin := on, this.afinT := A_TickCount + 150    ; Windows tarda un par de cuadros en aplicarlo
        return true
    }
    static moviendo := false, conMover := false
    static MMover(w, l, m, h) {                             ; 0x231 empieza a arrastrar · 0x232 lo suelta
        if (h != App.hwnd || !this.Vivo())
            return
        Critical
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (m = 0x231) {
            this.moviendo := false
            ; (se probó copiar en cada movimiento: con el procesador no llega a tiempo, quedan copias fantasma y se traba)
            if this.Captura(px, py, true)                   ; todo el monitor de una vez; si no se pudo, sigue copiando en cada movimiento
                this.moviendo := true, this.kPrev := ""
        } else if this.moviendo {
            this.moviendo := false, this.reg := "", this.kPrev := ""
            this.Junta(0, 0, Gfx.w, Gfx.h, px, py)          ; vuelve a copiar solo lo de atrás, con la refracción
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static PuedeCopiar() => this.fuente || this.afin && A_TickCount >= this.afinT
    static Afinidad(h) {
        on := this.Vivo()
        if (on && !this.PonAfin(h, true))
            on := false
        if (!on && !this.fuente)                            ; sin vidrio propio: siempre vuelve a salir en las capturas
            DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", 0), this.afin := false
        if !this.fVive
            this.fVive := ObjBindMethod(this, "Vive")
        SetTimer(this.fVive, on ? 120 : 0), this.clave := "", this.reg := "", this.Teclas(on)
        if (on && !this.conMover)
            OnMessage(0x231, ObjBindMethod(this, "MMover")), OnMessage(0x232, ObjBindMethod(this, "MMover")), this.conMover := true
    }
    static Teclas(on) {                                     ; atajos de captura de pantalla de Windows
        if (on = this.conTeclas)
            return
        for t in ["$#+s", "$PrintScreen", "$#PrintScreen", "$!PrintScreen"]
            try Hotkey(t, ObjBindMethod(this, "Foto", SubStr(t, 2)), on ? "On" : "Off")
        this.conTeclas := on
    }
    static Foto(tecla, *) {                                 ; antes de la captura, la ventana vuelve a aparecer
        this.pausa := A_TickCount + 3000
        if this.afin {
            this.PonAfin(App.hwnd, false)
            loop 2
                try DllCall("dwmapi\DwmFlush")
        }
        SendInput(tecla = "#+s" ? "{Blind}s" : "{Blind}{PrintScreen}")
    }
    static Ajustes() => Tema.escarcha "|" Tema.tinte "|" Tema.refraccion "|" Tema.saturacion "|" Tema.capa "|" Tema.P.oscuro "|" Tema.tono "|" (Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))
    static Vive() {                                         ; cada 120 ms: si cambió lo de atrás, lo vuelve a mostrar
        Critical                                            ; sin esto, un dibujo podía meterse en el medio y cambiar las superficies que se están usando
        h := App.hwnd
        if (!this.Vivo() || !Gfx.g || !DllCall("IsWindowVisible", "ptr", h) || DllCall("IsIconic", "ptr", h))
            return
        if (A_TickCount < this.pausa)                      ; se está sacando una captura de pantalla
            return
        if (Tema.congela && DllCall("GetForegroundWindow", "ptr") != h)
            return this.PonAfin(h, false)                   ; congelado: no copia nada, así que puede salir en las capturas
        if !this.afin
            return this.PonAfin(h, true)                    ; volvió al frente: la saca de las capturas y espera a que se aplique
        if (App.pintando || App.sucio != "" || GetKeyState("LButton", "P") && App.HasOwnProp("arrastre") && App.arrastre)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Llave(h) != this.lista || this.clave = "")
            return App.Refresca()
        if !this.Captura(px, py)
            return
        this.Junta(0, 0, Gfx.w, Gfx.h, px, py)
        dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
        DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", h, "ptr", dc)
    }
    static Suelta(dc, bm) {
        if dc
            DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", bm)
    }
    ; Copia la zona de la ventana (con margen), la desenfoca, la tiñe y la deja en el fondo.
    ; Devuelve false si lo de atrás no cambió desde la última vez.
    static Captura(px, py, todo := false) {
        Critical
        if this.ocupado                                     ; nunca dos a la vez: la segunda usaría superficies que la primera está cambiando
            return false
        this.ocupado := true
        try
            return this.Captura2(px, py, todo)
        finally
            this.ocupado := false
    }
    ; todo: copia el monitor entero (al empezar a arrastrar), para mover la ventana sin volver a copiar
    static Captura2(px, py, todo := false) {
        if !this.PuedeCopiar()                              ; la ventana todavía sale en la pantalla copiada: se copiaría a sí misma
            return false
        mx := this.mon[1], my := this.mon[2], ww := Gfx.w, wh := Gfx.h, m := 64
        x0 := Max(mx, px - m), y0 := Max(my, py - m), x1 := Min(mx + this.mon[3], px + ww + m), y1 := Min(my + this.mon[4], py + wh + m)
        if todo
            x0 := mx, y0 := my, x1 := mx + this.mon[3], y1 := my + this.mon[4]
        rw := x1 - x0, rh := y1 - y0
        if (rw <= 0 || rh <= 0)
            return false
        if (rw > this.cw || rh > this.ch)
            this.Suelta(this.cdc, this.cbm), this.cw := Max(rw, this.cw), this.ch := Max(rh, this.ch), this.cdc := Gfx.Seccion(this.cw, this.ch, &hb, &bits), this.cbm := hb
        pan := this.fuente || DllCall("GetDC", "ptr", 0, "ptr")              ; fuente: solo para las pruebas
        DllCall("BitBlt", "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "ptr", pan, "int", x0, "int", y0, "uint", 0x40CC0020)
        if !this.fuente
            DllCall("ReleaseDC", "ptr", 0, "ptr", pan)
        ; se trabaja a la mitad del tamaño: alcanza para el desenfoque y es cuatro veces más rápido
        sw := Max(2, Ceil(rw / 2)), sh := Max(2, Ceil(rh / 2))
        if (sw > this.sAw || sh > this.sAh) {                ; solo cambia si la zona crece, nunca al mover la escarcha
            aw := Max(sw, Ceil(this.cw / 2) + 2), ah := Max(sh, Ceil(this.ch / 2) + 2)
            this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := 0
            this.sdc := Gfx.Seccion(aw, ah, &hb, &bits), this.sbm := hb, this.sbits := bits
            this.tdc := Gfx.Seccion(aw, ah, &hb2, &bits2), this.tbm := hb2
            if (!bits || !bits2) {
                this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := this.sAw := this.sAh := 0
                return false
            }
            this.sAw := aw, this.sAh := ah, this.prev := Buffer(aw * ah * 4, 0)
        }
        DllCall("SetStretchBltMode", "ptr", this.sdc, "int", 4), DllCall("SetBrushOrgEx", "ptr", this.sdc, "int", 0, "int", 0, "ptr", 0)
        DllCall("StretchBlt", "ptr", this.sdc, "int", 0, "int", 0, "int", sw, "int", sh, "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "uint", 0xCC0020)
        DllCall("GdiFlush")
        aj := this.Ajustes(), k := x0 "|" y0 "|" rw "|" rh "|" px "|" py "|" ww "|" wh "|" aj, n := this.sAw * 4 * sh
        if (!todo && k == this.kPrev && DllCall("ntdll\RtlCompareMemory", "ptr", this.sbits, "ptr", this.prev, "uptr", n, "uptr") = n)
            return (this.reg := px "|" py "|" ww "|" wh "|" aj, false)
        DllCall("RtlMoveMemory", "ptr", this.prev, "ptr", this.sbits, "uptr", n), this.kPrev := k
        this.Desenfoca(sw, sh, Round(Tema.escarcha / 100 * 24))
        ; agranda lo chico sobre el fondo, con saturación y tinte
        mw := this.mon[3], mh := this.mon[4]
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", mw, "int", mh, "int", mw * 4, "int", 0xE200B, "ptr", this.hbits, "ptr*", &dst := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", dst, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", sw, "int", sh, "int", this.sAw * 4, "int", 0x22009, "ptr", this.sbits, "ptr*", &src := 0)
        at := this.Matriz()
        dx := x0 - mx, dy := y0 - my
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", dx, "float", dy, "float", rw, "float", rh
            , "float", 0, "float", 0, "float", sw, "float", sh, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
        d := Tema.P.oscuro, sx := rw / sw, sy := rh / sh     ; píxeles de pantalla por píxel chico
        ; refracción: en los bordes se ve lo que hay un poco más afuera, como a través de un vidrio grueso
        if (!todo && Tema.refraccion > 0 && !(Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))) {
            b := Round((5 + Tema.refraccion / 100 * 17) * Gfx.esc), e := 1 + Tema.refraccion / 100 * 2.5, wx := px - x0, wy := py - y0
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
            for q in [[wx, wy, b, wh, wx - b * (e - 1), wy, b * e, wh], [wx + ww - b, wy, b, wh, wx + ww - b, wy, b * e, wh]
                , [wx, wy, ww, b, wx, wy - b * (e - 1), ww, b * e], [wx, wy + wh - b, ww, b, wx, wy + wh - b, ww, b * e]]
                DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4]
                    , "float", q[5] / sx, "float", q[6] / sy, "float", q[7] / sx, "float", q[8] / sy, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
            a := Round(Tema.refraccion / 100 * (d ? 70 : 110)) << 24 | 0xFFFFFF
            for q in [[wx, wy, b, wh, 0, a, 0], [wx + ww - b, wy, b, wh, 0, 0, a], [wx, wy, ww, b, 1, a, 0], [wx, wy + wh - b, ww, b, 1, 0, a]] {
                DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", Gfx.RectF(q[1] + dx - 1, q[2] + dy - 1, q[3] + 2, q[4] + 2), "uint", q[6], "uint", q[7], "int", q[5], "int", 0, "ptr*", &br := 0)
                DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", br, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4])
                DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
            }
        }
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", at), DllCall("gdiplus\GdipDisposeImage", "ptr", src)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", dst)
        DllCall("GdiFlush")
        this.reg := px "|" py "|" ww "|" wh "|" aj
        return true
    }
    ; Desenfoque parejo con GDI puro (anda igual en cualquier equipo): cada pasada promedia
    ; la imagen con una copia corrida 1, 2, 4, 8… píxeles, para un lado y para el otro.
    ; Juntas dan una campana suave, sin cuadraditos.
    static Desenfoca(w, h, r) {
        a := this.sdc, c := this.tdc, s := 1
        while (s <= r && s < w && s < h) {
            for q in [[0, 0, s, 0], [s, 0, 0, 0], [0, 0, 0, s], [0, s, 0, 0]] {      ; derecha, izquierda, abajo, arriba
                hz := A_Index <= 2
                DllCall("BitBlt", "ptr", c, "int", 0, "int", 0, "int", w, "int", h, "ptr", a, "int", 0, "int", 0, "uint", 0xCC0020)
                DllCall("gdi32\GdiAlphaBlend", "ptr", a, "int", q[1], "int", q[2], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s)
                    , "ptr", c, "int", q[3], "int", q[4], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s), "uint", 0x800000)
            }
            s *= 2
        }
        DllCall("GdiFlush")
    }
    ; saturación y tinte en una sola matriz de color: sale = k · (saturado) + (1 − k) · tono
    static Matriz() {
        s := Tema.saturacion / 100 * 2, d := Tema.P.oscuro
        k := 1 - Tema.tinte / 100 * (d ? 0.85 : 0.9)
        tn := d ? (Tema.tono = "Grafito" ? 0x202226 : 0x1C1C1C) : 0xF3F3F3
        T := [(tn >> 16 & 255) / 255, (tn >> 8 & 255) / 255, (tn & 255) / 255], L := [0.2126, 0.7152, 0.0722]
        m := Buffer(100, 0)
        loop 3 {
            i := A_Index
            loop 3
                NumPut("float", k * ((1 - s) * L[i] + (A_Index = i ? s : 0)), m, ((i - 1) * 5 + A_Index - 1) * 4)
        }
        loop 3
            NumPut("float", (1 - k) * T[A_Index], m, (20 + A_Index - 1) * 4)
        NumPut("float", 1, m, 23 * 4)                       ; opaco siempre
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0)
        DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", a, "int", 0, "int", 1, "ptr", m, "ptr", 0, "int", 0)
        return a
    }

}

; ══════════════════════════ CAMPOS CHICOS ═════════════════════════════
class Ed {
    __New(t := "", calc := false) {
        this.t := t, this.c := StrLen(t), this.a := this.c, this.calc := calc
        this.des := 0, this.ox := 0, this.tam := 15, this.f := "n", this.undo := []
    }
    Pon(t) {
        this.Guarda()
        this.t := t, this.c := this.a := StrLen(t)
    }
    Guarda() {
        if (!this.undo.Length || this.undo[-1] !== this.t)
            this.undo.Push(this.t)
        if (this.undo.Length > 60)
            this.undo.RemoveAt(1)
    }
    Deshace() {
        while this.undo.Length {
            t := this.undo.Pop()
            if (t !== this.t) {
                this.t := t, this.c := this.a := StrLen(t)
                return
            }
        }
    }
    Sel => SubStr(this.t, Min(this.a, this.c) + 1, Abs(this.a - this.c))
    Izq => SubStr(this.t, 1, this.c)
    Quita() {
        if (this.a = this.c)
            return false
        i := Min(this.a, this.c), f := Max(this.a, this.c)
        this.t := SubStr(this.t, 1, i) SubStr(this.t, f + 1), this.c := this.a := i
        return true
    }
    Mete(s) {
        this.Guarda(), this.Quita()
        this.t := SubStr(this.t, 1, this.c) s SubStr(this.t, this.c + 1)
        this.c += StrLen(s), this.a := this.c
    }
    Pieza() => this.c > 1 && (NumGet(StrPtr(this.t), (this.c - 2) * 2, "ushort") & 0xFC00) = 0xD800 ? 2 : this.c > 0 ? 1 : 0
    Atras() {
        this.Guarda()
        if !this.Quita() {
            n := this.Pieza()
            this.t := SubStr(this.t, 1, this.c - n) SubStr(this.t, this.c + 1), this.c -= n, this.a := this.c
        }
    }
    Supr() {
        this.Guarda()
        if !this.Quita()
            this.t := SubStr(this.t, 1, this.c) SubStr(this.t, this.c + 2)
    }
    Mueve(p, may) {
        p := Max(0, Min(StrLen(this.t), p)), d := p > this.c ? 1 : -1       ; sin quedar en medio de un emoji
        this.c := p && p < StrLen(this.t) && (NumGet(StrPtr(this.t), p * 2, "ushort") & 0xFC00) = 0xDC00 ? p + d : p
        if !may
            this.a := this.c
    }
    PosDe(x) {                                              ; índice del texto bajo el mouse
        x -= this.ox, prev := 0
        loop StrLen(this.t) {
            w := Gfx.MideC(SubStr(this.t, 1, A_Index), this.tam, this.f)
            if (x < (prev + w) / 2)
                return A_Index - 1
            prev := w
        }
        return StrLen(this.t)
    }
    Dibuja(x, y, w, h, tam, f, col, der, foco) {
        P := Tema.P
        this.tam := tam, this.f := f
        tot := Gfx.MideC(this.t, tam, f), xc := Gfx.MideC(this.Izq, tam, f)
        if (tot <= w - 2)
            ox := der ? x + w - tot - 2 : x
        else {
            this.des := Max(xc - w + 4, Min(this.des, xc))
            this.des := Max(0, Min(this.des, tot - w + 4)), ox := x - this.des
        }
        this.ox := ox
        App.Clip(x - 1, y, w + 2, h)
        if (foco && this.a != this.c) {
            xa := Gfx.MideC(SubStr(this.t, 1, this.a), tam, f)
            Gfx.Caja(ox + Min(xa, xc), y + h / 2 - tam * 0.7, Abs(xa - xc), tam * 1.4, 3, P.acSel)
        }
        Gfx.TextoC(this.t, ox, y, tot + 20, h, tam, col, 0, f)
        if (foco && App.parpadeo && this.a = this.c)
            Gfx.Linea(ox + xc + 0.5, y + h / 2 - tam * 0.62, ox + xc + 0.5, y + h / 2 + tam * 0.62, P.acento, 1.5)
        App.ClipFin()
    }
}

; ══════════════════════════ ARCHIVOS WAV ══════════════════════════════
; escribe un WAV y mantiene al día los datos del principio, así el archivo sirve aunque se corte la luz
class Actualiza {
    static web := "https://esqueletonbx.github.io/", api := "https://api.github.com/repos/", gh := "https://github.com/", via := 1, clave := "", cada := "abrir", est := "", nueva := "", nov := "", arch := "", falla := "", cuando := "", h := 0, t0 := 0, manual := false
    static cadas := ["abrir", "hora", "dia", "semana", "nunca"], cadaT := ["Cada vez que lo abro", "Cada hora", "Una vez por día", "Una vez por semana", "Nunca"]
    static Repo => "EsqueletonBX/" RegExReplace(this.clave, "(Modern[oa]s?|BX)$", "-$1")       ; TiempoBX → Tiempo-BX (y los viejos: Bloc-Moderno…)
    static Cfg => App.dir "\config.ini"
    static Temp => A_Temp "\" this.clave "-Instalador.exe"
    static Ini(clave, buscar := true) {
        this.clave := clave, this.cada := IniRead(this.Cfg, "actualizaciones", "cada", IniRead(this.Cfg, "actualizaciones", "sola", 1) = 0 ? "nunca" : "abrir"), this.cuando := IniRead(this.Cfg, "actualizaciones", "cuando", "")
        this.fMira := ObjBindMethod(this, "Mira"), v := IniRead(this.Cfg, "actualizaciones", "version", "")
        try FileDelete(this.Temp)                           ; el instalador de la actualización anterior
        if (v != App.version)
            this.Anota("version", App.version), v != "" && VerCompare(App.version, v) > 0 ? App.Aviso("Listo: se actualizó a la versión " App.version) : 0
        if !this.Cual
            this.cada := "abrir"
        if buscar
            SetTimer(ObjBindMethod(this, "Turno", true), -1200), SetTimer(ObjBindMethod(this, "Turno"), 3600000)
    }
    static Anota(k, v) {
        try DirCreate(App.dir), IniWrite(v, this.Cfg, "actualizaciones", k)
    }
    static Cual {                                           ; lugar de la opción elegida en la lista
        get {
            for k in this.cadas
                if (k = this.cada)
                    return A_Index
            return 0
        }
    }
    static Turno(abre := false) {                           ; ¿ya toca buscar?
        m := 99999
        if (this.cuando != "")                              ; vacía, AutoHotkey la toma como «ahora»
            try m := DateDiff(A_Now, this.cuando, "Minutes")
        if (abre && (p := IniRead(this.Cfg, "actualizaciones", "pendiente", "")) != "" && VerCompare(p, App.version) > 0)
            m := 99999                                      ; ya se había encontrado una y quedó sin instalar
        cada := Map("abrir", abre ? 0 : 1200, "hora", 55, "dia", 1200, "semana", 9900)
        if (this.cada != "nunca" && (m >= cada[this.cada] || m < 0) && !this.h)
            this.Busca()
    }
    static AlVolver() {                                     ; ya estaba abierto y se trajo adelante: cuenta como abrirlo
        if (this.cada = "abrir" && this.clave != "" && !this.h && (!this.t0 || A_TickCount - this.t0 >= 600000))
            this.Busca()                                    ; como mucho cada 10 minutos, para que GitHub no lo corte
    }
    static PonCada(i) => (this.cada := this.cadas[i], this.Anota("cada", this.cada), App.Refresca(), this.Turno())
    static DetCada => this.cada = "nunca" ? "Está apagado: podés buscarlas con el botón de arriba" : "Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"
    static Pide(via) {                                      ; 1: datos del release · 2: la página del último release, por si GitHub limita lo primero
        this.via := via
        try {
            this.h := ComObject("WinHttp.WinHttpRequest.5.1"), this.h.SetTimeouts(15000, 15000, 15000, 60000)
            this.h.Open("GET", via = 1 ? this.api this.Repo "/releases/latest" : this.gh this.Repo "/releases/latest", true)
            this.h.SetRequestHeader("User-Agent", this.clave "/" App.version), this.h.SetRequestHeader("Cache-Control", "no-cache")
            if (via = 1)
                this.h.SetRequestHeader("Accept", "application/vnd.github+json")
            this.h.Send(), this.t0 := A_TickCount, SetTimer(this.fMira, 200)
        } catch
            this.Mal("No se pudo conectar. Revisá internet")
        App.Refresca()
    }
    static Busca(manual := false, *) {
        if this.h
            return
        this.manual := manual, this.est := "busca", this.falla := "", this.Pide(1)
    }
    static Mal(t) {
        SetTimer(this.fMira, 0), this.h := 0, this.falla := t, this.est := this.nueva != "" ? "hay" : this.manual ? "falla" : "", App.Refresca()
        if (t != "" && this.manual && App.vista != "ajus")
            App.Aviso(t)
    }
    static Mira() {                                         ; espera sin trabar la ventana
        s := 0, t := ""
        try {
            this.h.WaitForResponse(0)
            try s := this.h.Status
        } catch
            return this.Mal("No se pudo conectar. Revisá internet")
        if (s = 200)
            try b := this.h.ResponseBody, t := Trim(StrGet(NumGet(ComObjValue(b), 8 + A_PtrSize, "ptr"), b.MaxIndex() + 1, "UTF-8"), " `t`r`n")
        if (!s || this.via = 1 && s = 200 && !(SubStr(t, -1) = "}" && InStr(t, '"body"'))) {      ; todavía no llegó, o llegó una parte
            if (A_TickCount - this.t0 > 25000)
                this.Mal(s ? "GitHub no trajo los datos esperados" : "Tardó demasiado. Probá de nuevo más tarde")
            return
        }
        SetTimer(this.fMira, 0), dir := ""
        try dir := this.h.Option[1]                         ; la dirección a la que llevó «latest» termina en el número de versión
        this.h := 0
        if (this.via = 1 && s = 200)
            return this.Lee(t)
        if (this.via = 1 && s != 404)
            return this.Pide(2)
        if (s = 200 && (RegExMatch(dir, "/releases/tag/([^/?#]*?(\d+(?:\.\d+)+))$", &v) || RegExMatch(t, "/\Q" this.Repo "\E/releases/tag/([^/?#`"&<> ]*?(\d+(?:\.\d+)+))[`"&]", &v)))
            return this.Compara(v[2], "", this.gh this.Repo "/releases/download/" v[1] "/" this.clave "-Instalador.exe")
        this.Mal(s = 404 || s = 200 ? "Todavía no hay versiones publicadas" : "GitHub no respondió bien (" s "). Probá más tarde")
    }
    static Lee(t) {
        if !RegExMatch(t, '"tag_name"\s*:\s*"[^"]*?(\d+(?:\.\d+)+)"', &v)
            return this.Mal("GitHub no trajo los datos esperados")
        u := RegExMatch(t, '"browser_download_url"\s*:\s*"([^"\\]+/' this.clave '-Instalador\.exe)"', &a) && InStr(a[1], this.gh this.Repo "/") = 1 ? a[1] : ""
        this.Compara(v[1], RegExMatch(t, '"body"\s*:\s*"((?:[^"\\]++|\\.)*+)"', &n) ? this.Renglon(n[1]) : "", u)
    }
    static Renglon(s) {                                     ; el primer renglón del texto del release, sin las marcas de formato
        for q in StrSplit(StrReplace(StrReplace(s, "\\", Chr(1)), "\r", "\n"), "\n") {
            while RegExMatch(q, "\\u([0-9a-fA-F]{4})", &u)
                q := StrReplace(q, u[0], Chr(Integer("0x" u[1])))
            q := StrReplace(StrReplace(StrReplace(q, '\"', '"'), "\/", "/"), Chr(1), "\")
            q := Trim(RegExReplace(RegExReplace(Trim(q), "^(?:#+|[-*•])\s+"), "\*\*|``"))
            if (q != "")
                return StrLen(q) > 100 ? RTrim(SubStr(q, 1, 99)) "…" : q
        }
        return ""
    }
    static Compara(v, nov, u) {
        this.cuando := A_Now, this.Anota("cuando", A_Now)
        if (u = "" || VerCompare(v, App.version) <= 0) {    ; sin instalador adjunto, todavía no está lista
            this.nueva := "", this.est := "dia", App.Refresca()
            return
        }
        this.Anota("pendiente", v), otra := this.nueva != v, this.nueva := v, this.nov := nov, this.arch := u, this.est := "hay", App.Refresca()
        if (!this.manual && otra)
            App.Aviso("Hay una versión nueva, la " v ". Tocá el botón de arriba para actualizar")
    }
    static Puesta => A_IsCompiled && InStr(A_ScriptFullPath, EnvGet("LOCALAPPDATA") "\Programs\") = 1
    static Instala(*) {
        if !this.Puesta {                                   ; se usa sin instalar: la baja de la página
            try Run(this.web)
            return
        }
        if (this.h || !App.PuedeCerrar())
            return
        this.manual := true, this.falla := "", this.est := "baja", this.h := 1, App.Refresca()
        SetTimer(() => this.Baja(), -50)                    ; primero que se vea «Descargando…»
    }
    static Baja() {
        try FileDelete(this.Temp)
        try Download("*0 " this.arch, this.Temp)      ; la ventana sigue respondiendo mientras baja
        catch
            return this.Mal("No se pudo descargar. Revisá internet")
        this.h := 0
        if !this.Sana(this.Temp) {
            try FileDelete(this.Temp)
            return this.Mal("La descarga llegó incompleta. Probá de nuevo más tarde")
        }
        if !App.PuedeCerrar()                               ; empezó a usarlo mientras bajaba
            return this.Mal("")
        try Run('"' this.Temp '" /silencioso /abrir')
        catch
            return this.Mal("Windows no dejó abrir el instalador")
        App.CierraYa()
    }
    static Sana(f) {                                        ; ¿es el instalador de esa versión, y está entero?
        try {
            b := FileRead(f, "RAW"), p := NumGet(b, 60, "uint"), n := NumGet(b, p + 6, "ushort"), s := p + 24 + NumGet(b, p + 20, "ushort"), fin := 0
            if (NumGet(b, 0, "ushort") != 0x5A4D || NumGet(b, p, "uint") != 0x4550)
                return false
            loop n
                fin := Max(fin, NumGet(b, s + (A_Index - 1) * 40 + 16, "uint") + NumGet(b, s + (A_Index - 1) * 40 + 20, "uint"))
            return b.Size >= fin && VerCompare(FileGetVersion(f), this.nueva ".0") = 0
        }
        return false
    }
    ; ── En la página de Ajustes ────────────────────────────────────────
    static Titulo => this.est = "hay" || this.est = "baja" ? "Versión " this.nueva " disponible" : this.est = "dia" ? "Tenés la última versión" : "Versión " App.version
    static Detalle {
        get {
            if (this.falla != "")
                return this.falla
            if (this.est = "hay")
                return this.nov != "" ? this.nov : "Tarda unos segundos y se vuelve a abrir sola"
            if (this.est = "baja")
                return "Cuando termine, se cierra y se vuelve a abrir ya actualizado"
            return this.cuando = "" ? "Todavía no se buscaron actualizaciones" : "Última búsqueda: " FormatTime(this.cuando, "dd/MM/yyyy HH:mm")
        }
    }
    ; botón arriba de la ventana, mientras haya una versión nueva. xd: borde derecho. Devuelve lo que ocupa
    static Arriba(xd, y, corto := false) {
        if (this.nueva = "" || App.vista = "ajus")
            return 0
        P := Tema.P, id := "act.p", oc := this.est = "baja", t := oc ? "Descargando…" : corto ? "Actualizar" : "Actualizar a la " this.nueva
        w := Ceil(Gfx.Mide(t, 13, "s")) + 24, x := xd - w
        App.Fondo(id, x, y, w, 26, 6, oc ? P.num : P.acento), Gfx.Texto(t, x, y - 1, w, 26, 13, oc ? P.texto3 : P.enAcento, 1, "s", true)
        App.Hit(id, x, y, w, 26, oc ? 0 : () => SetTimer(() => this.Instala(), -1))
        return w + 10
    }
    static Boton(x, y, w) {
        P := Tema.P, id := "act.b", hay := this.est = "hay", oc := this.h != 0
        t := this.est = "busca" ? "Buscando…" : this.est = "baja" ? "Descargando…" : hay ? "Actualizar ahora" : "Buscar actualizaciones"
        App.Fondo(id, x, y, w, 36, 6, hay ? P.acento : P.num), Gfx.Borde(x, y, w, 36, 6, P.borde), Gfx.Texto(t, x, y - 1, w, 36, 13.5, hay ? P.enAcento : oc ? P.texto3 : P.texto, 1, hay ? "s" : "n", true)
        App.Hit(id, x, y, w, 36, oc ? 0 : hay ? () => SetTimer(() => this.Instala(), -1) : () => this.Busca(true))
    }
}
; ══════════════════════════ DESPLAZAMIENTO SUAVE ══════════════════════
class Rueda {
    static meta := Map(), pos := Map(), puesto := Map(), anda := false, fn := 0, propio := false
    static tira := 0, fPre := 0                             ; tira: toda la página de Ajustes ya dibujada, a lo largo
    static Gira(k, d) {                                     ; k: lista o página · d: cuánto se mueve
        mx := App.lim[k].max, a := App.scr.Get(k, 0)
        if !App.animV {
            App.scr[k] := Max(0, Min(mx, a + d))
            if !this.Muestra(k)
                App.Refresca()
            return
        }
        if !this.meta.Has(k)
            App.scr[k] := a := Round(a * Gfx.esc) / Gfx.esc, this.meta[k] := a, this.pos[k] := a, this.puesto[k] := a
        this.meta[k] := Max(0, Min(mx, this.meta[k] + d))
        if this.anda
            return
        if !this.fn
            this.fn := ObjBindMethod(this, "Corre")
        this.anda := true, SetTimer(this.fn, -1)
    }
    static Ms() {
        static f := (DllCall("QueryPerformanceFrequency", "int64*", &q := 0), q)
        DllCall("QueryPerformanceCounter", "int64*", &t := 0)
        return t / f * 1000
    }
    static Corre() {                                        ; un paso por cada cuadro de la pantalla, hasta llegar
        Critical("Off")
        t := this.Ms() - 12, listo := true
        try while this.meta.Count {
            ah := this.Ms()
            if (App.sucio = "" || ah - t > 200)
                listo := this.Paso(Min(50, ah - t)), t := ah
            if listo
                try DllCall("dwmapi\DwmFlush")
            if (this.Ms() - ah < 4)                         ; sin composición de Windows no espera: se espera acá
                DllCall("Sleep", "uint", 7)
            Sleep(-1)                                       ; atiende la rueda, el mouse y el dibujo
        }
        this.meta.Clear(), this.anda := false, this.Final()
        if !this.fLibera
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -30000)                       ; cinco segundos sin deslizar: se tira la tira
    }
    ; al terminar de deslizar, el dibujo completo de la ventana espera a que quede quieta un momento:
    ; si llegaba otro giro de la rueda justo mientras se dibujaba, se sentía el tirón (1.2.0)
    static fFin := 0
    static Final() {
        if (App.vista = "ajus" && this.tira && this.tira.ok && App.sucio = "") {
            if !this.fFin
                this.fFin := ObjBindMethod(this, "FinYa")
            SetTimer(this.fFin, -450)
        } else
            this.propio := true, App.Refresca(), this.propio := false
    }
    static FinYa() {
        if (this.anda || App.arrastre || App.vista != "ajus")
            return
        this.propio := true, App.Refresca(), this.propio := false
    }
    ; arrastrar la barra: se copia el pedazo ya dibujado. Si justo había un dibujo pendiente, sale en el acto
    ; y el próximo movimiento ya copia (antes cada movimiento volvía a dibujar la página entera)
    static Arrastra() {
        if this.Muestra("ajus")
            return
        this.propio := true, App.Refresca(), this.propio := false
        if (App.vista = "ajus" && App.hwnd && !App.pintando)
            DllCall("UpdateWindow", "ptr", App.hwnd)
    }
    static Paso(dt) {                                       ; devuelve si ya quedó en pantalla
        Critical
        cual := ""
        for k in this.meta.Clone() {
            if (!App.lim.Has(k) || App.scr.Get(k, 0) != this.puesto[k]) {      ; cambió de página, o se movió la barra con el mouse
                this.meta.Delete(k)
                continue
            }
            f := this.meta[k] - this.pos[k], mn := 1 / Gfx.esc, s := Max(mn, Abs(f) * (1 - Exp(-dt / 60)))      ; nunca menos de un píxel: así no se arrastra al llegar
            this.pos[k] := Abs(f) <= s ? this.meta[k] : this.pos[k] + (f > 0 ? s : -s)
            App.scr[k] := this.puesto[k] := Round(this.pos[k] * Gfx.esc) / Gfx.esc       ; en píxeles enteros, para que el texto no tiemble
            if (this.pos[k] = this.meta[k])
                this.meta.Delete(k)
            cual := k
        }
        r := cual = "" || this.meta.Count < 2 && this.Muestra(cual)
        if !r
            this.propio := true, App.Refresca(), this.propio := false
        Critical("Off")
        return r
    }
    ; ── Ajustes: la página se dibuja entera una vez, y al moverla solo se copia el pedazo que se ve ──
    static Vence() {                                        ; algo cambió: la próxima vez se vuelve a dibujar
        if (this.propio || SubStr(App.presion, 1, 6) = "barra." && App.vista = "ajus")
            return
        if (this.tira && App.vista != "ajus")
            this.Suelta(), SetTimer(ObjBindMethod(Gfx, "Recorta"), -1000)
        if this.tira
            this.tira.ok := false
        if (App.vista = "ajus") {                           ; se arma en un momento libre: así el primer giro no se traba
            if !this.fPre
                this.fPre := ObjBindMethod(this, "Antes")
            SetTimer(this.fPre, -250)
        }
    }
    ; la tira ocupa varios MB: si no se desliza por un rato, se tira y se devuelve la memoria
    static fLibera := 0
    static Libera() {
        if (this.anda || App.arrastre || !this.tira)
            return
        this.Suelta(), Gfx.Recorta()
    }
    static Antes() {                                        ; la prepara apenas hay un momento libre
        if (App.vista != "ajus" || App.arrastre)
            return
        if (App.sucio != "" || App.pintando)
            SetTimer(this.fPre, -250)
        else if this.Puede("ajus")
            this.Prepara()
    }
    static Puede(k) => k = "ajus" && App.vista = "ajus" && !App.pintando && !App.pop && !(App.HasOwnProp("dlg") && App.dlg) && App.avisoT = ""
        && !(Tema.material = "HyperGlass" && !Tema.win) && Gfx.g && App.escUsada = Gfx.esc && App.lim.Has(k) && App.lim[k].max > 0
    static Suelta() {
        if (t := this.tira)
            this.tira := 0, DllCall("gdiplus\GdipDeleteGraphics", "ptr", t.g), DllCall("gdiplus\GdipDisposeImage", "ptr", t.bmp), DllCall("SelectObject", "ptr", t.hdc, "ptr", t.viejo), DllCall("DeleteObject", "ptr", t.hbm), DllCall("DeleteDC", "ptr", t.hdc)
    }
    static Prepara() {
        Critical
        L := App.lim["ajus"], e := Gfx.esc, w := Gfx.w, alto := Gfx.h + Ceil(L.max * e) + 1
        if ((t := this.tira) && t.ok && t.w = w && t.esc = e && t.y = L.y && t.max = L.max && t.x = L.x)
            return true
        if (w * alto > 30000000 || App.pintando)
            return false
        P := ["g", "hdc", "hbm", "viejo", "bmp", "w", "h"], g0 := {}, t := this.tira
        for n in P
            g0.%n% := Gfx.%n%
        if (t && (t.w != w || t.h != alto || t.esc != e))
            this.Suelta(), t := 0
        l0 := App.lim, s0 := App.scr["ajus"], so := App.sobre, an := App.anim, sg := App.sigue, h0 := App.hitsN, c0 := App.clips, z0 := App.HasOwnProp("zona") ? App.zona : 0, l1 := App.lim.Clone(), ap := App.HasOwnProp("pildora") ? [App.altoPrev, App.pildora] : 0
        l1["ajus"] := {x: L.x, y: L.y, w: L.w, h: L.h, max: 0}
        App.pintando := true                                ; un dibujo que llegue mientras tanto espera su turno
        try {
            if t {
                for n in P
                    Gfx.%n% := t.%n%
            } else
                Gfx.g := 0, Gfx.Lienzo(w, alto)
            App.lim := l1, App.scr["ajus"] := 0, App.sobre := "", App.anim := Map()
            App.Pinta(w / e, alto / e, [L.x, L.y, L.w, alto / e - L.y])
            DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
            t := {ok: true, esc: e, x: L.x, y: L.y, max: L.max}
            for n in P
                t.%n% := Gfx.%n%
            this.tira := t
        } finally {
            for n in P
                Gfx.%n% := g0.%n%
            App.lim := l0, App.scr["ajus"] := s0, App.sobre := so, App.anim := an, App.sigue := sg, App.hitsN := h0, App.clips := c0, App.zona := z0, App.pintando := false
            if ap
                App.altoPrev := ap[1], App.pildora := ap[2]
            if App.repinta                                  ; llegó un pedido de dibujo mientras tanto
                App.repinta := false, this.propio := true, App.Refresca(), this.propio := false
        }
        return true
    }
    static Muestra(k) {                                     ; copia a la ventana el pedazo que corresponde
        if (!this.Puede(k) || App.sucio != "" || !this.Prepara())
            return false
        Critical
        t := this.tira, L := App.lim[k], e := Gfx.esc, sc := Round(App.scr[k] * e)
        x := Ceil((L.x + 12) * e), y := Floor(L.y * e), w := Round((L.x + L.w) * e) - x, h := Round((L.y + L.h) * e) - y
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("BitBlt", "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", t.hdc, "int", x, "int", y + sc, "uint", 0xCC0020)
        DllCall("GdiFlush")
        al := Max(24, L.h * L.h / (L.h + L.max)), an := App.presion = "barra." k || App.sobre = "barra." k ? 6 : 3
        Gfx.Caja(L.x + L.w - 4 - an, L.y + 3 + (L.h - 6 - al) * App.scr[k] / L.max, an, al, an / 2, Tema.P.texto3)
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
        this.Botones(L, App.scr[k])
        dc := DllCall("GetDC", "ptr", App.hwnd, "ptr"), de := Tema.falso ? Papel.Junta(x, y, w, h) : Gfx.hdc
        DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", w, "int", h, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", App.hwnd, "ptr", dc)
        if !this.fLibera                                    ; también al arrastrar la barra: si después no se usa, se tira
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -30000)
        return true
    }
    static Botones(L, s) {                                  ; los botones se corren junto con el dibujo
        d := s - (L.HasOwnProp("va") ? L.va : L.s0), L.va := s
        if !d
            return
        q := []
        for z in App.hits {
            if (z.x >= L.x + 18 && z.x + z.w <= L.x + L.w - 14 && z.y >= L.y && z.y < L.y + L.h) {
                b := Min(L.y + L.h, z.y + z.h - d), z.y := Max(L.y, z.y - d), z.h := b - z.y
                if (z.h <= 0) {
                    App.rects.Delete(z.id)
                    continue
                }
                App.rects[z.id] := [z.x, z.y, z.w, z.h]
            }
            q.Push(z)
        }
        App.hits := q
    }
}
; ══════════════════════════ IDIOMA DE LA INTERFAZ ════════════════════════
; Los textos se escriben en español en todo el programa y se traducen al dibujarlos.
; Lo que escribe la persona (documentos, nombres de archivo, búsquedas) nunca pasa por acá.
class Lengua {
    static lang := "es", en := Map(), pat := [], falta := 0
    static nombres := ["Español", "English"], codigos := ["es", "en"]
    static Sistema() {                                      ; español si Windows está en español; si no, inglés
        id := 0
        try id := DllCall("GetUserDefaultUILanguage", "ushort")
        return (id & 0x3FF) = 0x0A ? "es" : "en"
    }
    static Pon(c) {
        this.lang := c = "en" ? "en" : "es", this.ya.Clear()
        if (this.lang = "en" && !this.en.Count)            ; la lista se carga recién cuando hace falta
            LenguaEn.Carga()
    }
    static ya := Map()                                      ; lo que ya se tradujo con un patrón, o que no tiene traducción
    static Tr(s) {
        if (this.lang = "es" || !(s is String) || s = "")
            return s
        if this.en.Has(s)
            return this.en[s]
        if this.ya.Has(s)
            return this.ya[s]
        r := s
        if RegExMatch(s, "[A-Za-zÁÉÍÓÚáéíóúñÑ]")             ; los números solos no se traducen
            for p in this.pat                               ; textos armados con datos: «Lín 3, Col 5», «¿Reemplazar «nota.txt»?»
                if RegExMatch(s, p[1], &m) {
                    r := p[2] is String ? RegExReplace(s, p[1], p[2]) : p[2](m)
                    break
                }
        if (r == s && this.falta && RegExMatch(s, "[a-zA-ZáéíóúñÁÉÍÓÚÑ]{3}"))   ; solo para las pruebas: anota lo que falta traducir
            this.falta[s] := 1
        if (this.ya.Count > 3000)
            this.ya.Clear()
        return this.ya[s] := r
    }
    static Lineas(s) {                                      ; un texto de varios renglones: cada uno por separado
        if (this.lang = "es" || !InStr(s, "`n"))
            return this.Tr(s)
        r := ""
        loop parse s, "`n"
            r .= (A_Index = 1 ? "" : "`n") this.Tr(A_LoopField)
        return r
    }
}
Tr(s) => Lengua.Tr(s)

; ══════════════════════════ TRADUCCIONES AL INGLÉS ════════════════════════
; Se genera con act/hace_en.py a partir de act/en_comun.py y en.py: no editar a mano.
class LenguaEn {
    static Carga() {
        m := Lengua.en, p := Lengua.pat
        m["Sistema"] := "System"
        m["Oscuro"] := "Dark"
        m["Claro"] := "Light"
        m["Acrílico"] := "Acrylic"
        m["Sólido"] := "Solid"
        m["Predeterminado"] := "Default"
        m["Grafito"] := "Graphite"
        m["Más transparente"] := "More transparent"
        m["Más opaco"] := "More opaque"
        m["Letra predeterminada"] := "Default font"
        m["La del texto que no tiene otra elegida con el botón Aa"] := "For text that has no other font picked with the Aa button"
        m["Letra"] := "Font"
        m["Letra de todo el texto: "] := "Font for all the text: "
        m["Letra de lo seleccionado: "] := "Font for the selection: "
        m["Letra de toda la nota: "] := "Font for the whole note: "
        m["la predeterminada"] := "the default one"
        m["Letra más gruesa"] := "Bolder text"
        m["Grosor de la letra"] := "Text weight"
        m["Probá cuál se lee mejor en tu pantalla"] := "Try which one reads best on your screen"
        m["Semi negrita"] := "Semibold"
        m["Negrita"] := "Bold"
        m["Extra negrita"] := "Extra bold"
        m["Para leer mejor: el texto normal pasa a semi negrita"] := "Easier to read: normal text becomes semibold"
        m["Tamaño de la letra"] := "Text size"
        m["Solo el texto: los botones quedan iguales"] := "Only the text: buttons stay the same"
        m["Tono del fondo"] := "Background tone"
        m["Predeterminado usa el de cada material; Grafito, un gris azulado"] := "Default uses each material's own; Graphite, a bluish gray"
        m["Nítido"] := "Sharp"
        m["Suave"] := "Smooth"
        m["Automático"] := "Automatic"
        m["Fondo de pantalla"] := "Wallpaper"
        m["Celeste"] := "Sky blue"
        m["Menta"] := "Mint", m["Azul"] := "Blue", m["Índigo"] := "Indigo", m["Púrpura"] := "Purple", m["Rubí"] := "Ruby", m["Mandarina"] := "Tangerine", m["Ámbar"] := "Amber", m["Verde"] := "Green"
        m["Violeta"] := "Violet"
        m["Rosa"] := "Pink"
        m["Naranja"] := "Orange"
        m["Rojo"] := "Red"
        m["Amarillo"] := "Yellow"
        m["Sistema (el de Windows)"] := "System (the Windows one)"
        m["Ajustes"] := "Settings"
        m["Actualizaciones"] := "Updates"
        m["Apariencia"] := "Appearance"
        m["Idioma"] := "Language"
        m["Idioma de los menús y botones"] := "Language of menus and buttons"
        m["Buscar actualizaciones automáticamente"] := "Check for updates automatically"
        m["Material de la ventana"] := "Window material"
        m["Origen del efecto"] := "Effect source"
        m["Todos los materiales, menos Sólido, muestran tu fondo desenfocado"] := "All materials except Solid show your blurred wallpaper"
        m["Automático elige lo mejor para cada material"] := "Automatic chooses the best for each material"
        m["Tono liso, sin transparencia"] := "Plain color, no transparency"
        m["Tono liso: tu Windows no está mostrando la transparencia"] := "Plain color: your Windows is not showing transparency"
        m["Dibujado por el programa con tu fondo de pantalla"] := "Drawn by the app using your wallpaper"
        m["Dibujado por Windows"] := "Drawn by Windows"
        m["Color de fondo"] := "Background color"
        m["El de cada material, o el gris azulado del tema graphite de rustyfiles"] := "Each material's own, or the bluish gray of rustyfiles' graphite theme"
        m["Se nota en el tema oscuro y con el fondo liso"] := "Noticeable in the dark theme with a plain background"
        m["Transparencia"] := "Transparency"
        m["Con este material no cambia nada: el fondo es liso"] := "With this material it changes nothing: the background is plain"
        m["Cuánto se ve lo que hay detrás"] := "How much of what is behind shows through"
        m["Tema"] := "Theme"
        m["Oscuro, claro o el que use Windows"] := "Dark, light or whatever Windows uses"
        m["Color de acento"] := "Accent color"
        m["Tamaño de la interfaz"] := "Interface size"
        m["Agranda o achica menús y botones"] := "Makes menus and buttons bigger or smaller"
        m["Letra de los menús"] := "Menu font"
        m["Nítido usa el ClearType de Windows cuando el fondo es liso"] := "Sharp uses Windows ClearType when the background is plain"
        m["Animaciones"] := "Animations"
        m["Al minimizar, maximizar y pasar el mouse"] := "When minimizing, maximizing and hovering"
        m["Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo."] := "Made by EsqueletonBX with AutoHotkey 2.0.35. You don't need to install AutoHotkey to use it."
        m["Abrir Configuración"] := "Open Settings"
        m["No se pudo abrir Configuración"] := "Couldn't open Settings"
        m["Te lleva a Configuración. Windows pide que lo elijas vos"] := "Takes you to Windows Settings. Windows asks you to choose it yourself"
        m["Siempre visible"] := "Always on top"
        m["Siempre visible: activado"] := "Always on top: on"
        m["Siempre visible: desactivado"] := "Always on top: off"
        m["Aceptar"] := "OK"
        m["Cancelar"] := "Cancel"
        m["Cerrar"] := "Close"
        m["Guardar"] := "Save"
        m["Minimizar"] := "Minimize"
        m["Maximizar"] := "Maximize"
        m["Restaurar"] := "Restore"
        m["Primero respondé la pregunta que está abierta"] := "First answer the open question"
        m["Cada vez que lo abro"] := "Every time I open it"
        m["Cada hora"] := "Every hour"
        m["Una vez por día"] := "Once a day"
        m["Una vez por semana"] := "Once a week"
        m["Nunca"] := "Never"
        m["Está apagado: podés buscarlas con el botón de arriba"] := "It's off: you can check with the button above"
        m["Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"] := "Sends none of your data. It only lets you know: you choose when to install"
        m["No se pudo conectar. Revisá internet"] := "Couldn't connect. Check your internet"
        m["GitHub no trajo los datos esperados"] := "GitHub didn't return the expected data"
        m["Tardó demasiado. Probá de nuevo más tarde"] := "It took too long. Try again later"
        m["Todavía no hay versiones publicadas"] := "No versions published yet"
        m["No se pudo descargar. Revisá internet"] := "Couldn't download. Check your internet"
        m["La descarga llegó incompleta. Probá de nuevo más tarde"] := "The download was incomplete. Try again later"
        m["Windows no dejó abrir el instalador"] := "Windows didn't allow opening the installer"
        m["Tenés la última versión"] := "You have the latest version"
        m["Tarda unos segundos y se vuelve a abrir sola"] := "It takes a few seconds and reopens by itself"
        m["Cuando termine, se cierra y se vuelve a abrir ya actualizado"] := "When it's done, it closes and reopens already updated"
        m["Todavía no se buscaron actualizaciones"] := "Updates haven't been checked yet"
        m["Descargando…"] := "Downloading…"
        m["Actualizar"] := "Update"
        m["Buscando…"] := "Checking…"
        m["Actualizar ahora"] := "Update now"
        m["Buscar actualizaciones"] := "Check for updates"
        m["Vidrio en vivo: se ve lo que hay detrás de la ventana"] := "Live glass: shows what is behind the window"
        m["Ver lo que hay detrás"] := "Show what is behind"
        m["Tu Windows no lo permite: se ve el fondo de pantalla"] := "Your Windows doesn't allow it: the wallpaper is shown"
        m["En vivo: íconos y ventanas de atrás"] := "Live: icons and windows behind"
        m["Solo el fondo de pantalla. La ventana sale en las capturas"] := "Only the wallpaper. The window appears in screenshots"
        m["Escarcha"] := "Frost"
        m["Cuánto se desenfoca lo que hay detrás"] := "How much what is behind is blurred"
        m["Tinte"] := "Tint"
        m["Oscurece o aclara el vidrio para que se lea bien"] := "Darkens or lightens the glass so text is easy to read"
        m["Refracción de bordes"] := "Edge refraction"
        m["Los bordes curvan lo de atrás, como un vidrio grueso"] := "The edges bend what is behind, like thick glass"
        m["Saturación de color"] := "Color saturation"
        m["Colores más apagados o más vivos"] := "Duller or more vivid colors"
        m["Capa de superficie"] := "Surface layer"
        m["Un velo claro y parejo por encima del vidrio"] := "An even, light veil over the glass"
        m["Sin refracción si está maximizada"] := "No refraction when maximized"
        m["Desactiva la refracción de bordes en las ventanas maximizadas"] := "Turns off edge refraction on maximized windows"
        m["Congelar el vidrio cuando no esté al frente"] := "Freeze the glass when not in front"
        m["Se actualiza solo mientras la ventana está adelante. Gasta menos"] := "Updates only while the window is in front. Uses less power"
        m["Configuración de HyperGlass"] := "HyperGlass settings"
        m["Los cambios se ven al instante"] := "Changes show instantly"
        m["Restablecer valores"] := "Reset to defaults"
        m["Cuánto se desenfoca. En 0 es transparente"] := "How much it blurs. At 0 it is clear"
        m["Cuánto tono del tema va encima del vidrio"] := "How much theme tone goes over the glass"
        m["Cuánto desvían los bordes lo de atrás"] := "How much the edges bend what is behind"
        m["Qué tan intensos se ven los colores"] := "How intense the colors look"
        m["Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"] := "How much the surfaces cover the glass. Too low is hard to read"
        m["Guarda la última imagen y gasta menos"] := "Keeps the last image and uses less power"
        m["Actualizar el vidrio al arrastrar"] := "Update the glass while dragging"
        m["Copia lo de atrás en cada movimiento. Puede quedar atrasado"] := "Copies what is behind on every move. It may lag behind"
        m["Mientras arrastrás, el fondo queda quieto y se actualiza al soltar"] := "While dragging, the background stays still and updates on release"
        m["Motor del vidrio"] := "Glass engine"
        m["Propio"] := "Own"
        m["Windows: fluido al arrastrar, con menos ajustes"] := "Windows: smooth when dragging, fewer settings"
        m["Windows no muestra transparencias: se usa el propio"] := "Windows isn't showing transparency: the app's own glass is used"
        m["Propio: todos los ajustes, quieto al arrastrar"] := "Own: all settings, still while dragging"
        m["Los efectos de transparencia de Windows están apagados: se usa el propio"] := "Windows transparency effects are off: the app's own glass is used"
        m["El origen del efecto es el fondo de pantalla: se usa el propio"] := "The effect source is the wallpaper: the app's own glass is used"
        m["Acrílico en gris liso, sin transparencia"] := "Acrylic in plain gray, no transparency"
        m["Primero detené la grabación"] := "Stop the recording first"
        m["Esperá a que termine de guardarse"] := "Wait until it finishes saving"
        m["Estás grabando"] := "You're recording"
        m["¿Guardamos lo que grabaste hasta ahora y cerramos?"] := "Save what you recorded so far and close?"
        m["Guardar y cerrar"] := "Save and close"
        m["Seguir grabando"] := "Keep recording"
        m["Micrófono"] := "Microphone"
        m["Sonido de la PC"] := "PC sound"
        m["Micrófono y sonido de la PC"] := "Microphone and PC sound"
        m["Predeterminado de Windows"] := "Windows default"
        m["Grabación"] := "Recording"
        m[" (recorte)"] := " (trimmed)"
        m["Windows no deja usar el micrófono"] := "Windows doesn't allow using the microphone"
        m["El permiso está apagado. En Configuración activá «Acceso al micrófono» y «Permitir que las aplicaciones de escritorio accedan al micrófono»."] := "The permission is off. In Settings turn on “Microphone access” and “Let desktop apps access your microphone”."
        m["No hay micrófono"] := "No microphone"
        m["Windows no encontró parlantes ni auriculares para escuchar lo que suena en la PC."] := "Windows didn't find speakers or headphones to hear what plays on the PC."
        m["Conectá un micrófono, o elegí «Sonido de la PC» para grabar lo que se escucha en los parlantes."] := "Connect a microphone, or choose “PC sound” to record what plays on the speakers."
        m["El micrófono está ocupado"] := "The microphone is busy"
        m["Otro programa lo está usando solo para él. Cerralo y volvé a probar."] := "Another program is using it exclusively. Close it and try again."
        m["No se pudo empezar a grabar"] := "Couldn't start recording"
        m["Fue muy corta: no se guardó nada"] := "It was too short: nothing was saved"
        m["¿Descartar la grabación?"] := "Discard the recording?"
        m["Descartar"] := "Discard"
        m["Grabación recuperada"] := "Recovered recording"
        m["Había una grabación sin terminar: se está recuperando"] := "There was an unfinished recording: recovering it"
        m["Marca quitada"] := "Marker removed"
        m["Se desconectó el micrófono. Lo grabado se guardó"] := "The microphone was disconnected. What was recorded was saved"
        m["No se pudo guardar"] := "Couldn't save"
        m["No se pudo guardar en la carpeta"] := "Couldn't save to the folder"
        m["Lo grabado no se perdió: se va a volver a intentar la próxima vez que abras el programa."] := "The recording wasn't lost: it will be retried the next time you open the app."
        m["Lo grabado no se perdió: elegí otra carpeta en Ajustes y volvé a abrir el programa."] := "The recording wasn't lost: choose another folder in Settings and reopen the app."
        m["Se copió 1 archivo a tu carpeta"] := "Copied 1 file to your folder"
        m["Solo se pueden traer audios M4A, MP3, WMA, FLAC, WAV o AAC"] := "Only M4A, MP3, WMA, FLAC, WAV or AAC audio can be added"
        m["No quedaría nada"] := "Nothing would be left"
        m["Quitar la parte marcada"] := "Remove the selected part"
        m["Conservar solo la parte marcada"] := "Keep only the selected part"
        m["Guardar una copia"] := "Save a copy"
        m["Reemplazar"] := "Replace"
        m["Cambiar el nombre"] := "Rename"
        m["Ya hay una grabación con ese nombre"] := "There is already a recording with that name"
        m["No se pudo cambiar el nombre. Puede estar abierta en otro programa"] := "Couldn't rename it. It may be open in another program"
        m["Va a la Papelera de reciclaje. Desde ahí la podés recuperar."] := "It goes to the Recycle Bin. You can restore it from there."
        m["Borrar"] := "Delete"
        m["No se pudo borrar. Puede estar abierta en otro programa"] := "Couldn't delete it. It may be open in another program"
        m["No se pudo abrir la carpeta"] := "Couldn't open the folder"
        m["Windows no lo pudo abrir"] := "Windows couldn't open it"
        m["Copiada: pegala con Ctrl+V en un chat, un correo o una carpeta"] := "Copied: paste it with Ctrl+V in a chat, an email or a folder"
        m["No se pudo copiar"] := "Couldn't copy"
        m["M4A (AAC), liviano y compatible"] := "M4A (AAC), light and compatible"
        m["MP3, para cualquier aparato"] := "MP3, for any device"
        m["WMA, de Windows"] := "WMA, Windows' own"
        m["FLAC, sin pérdida"] := "FLAC, lossless"
        m["WAV, sin comprimir"] := "WAV, uncompressed"
        m["Elegí otro nombre: esa es la grabación original"] := "Choose another name: that's the original recording"
        m["Pausar"] := "Pause"
        m["Reproducir"] := "Play"
        m["Espacio"] := "Space"
        m["Recortar"] := "Trim"
        m["Poner una marca acá"] := "Add a marker here"
        m["Cambiar el nombre…"] := "Rename…"
        m["Copiar el archivo"] := "Copy the file"
        m["Exportar en otro formato"] := "Export in another format"
        m["Mostrar en la carpeta"] := "Show in folder"
        m["Supr"] := "Del"
        m["Más nuevas primero"] := "Newest first"
        m["Más viejas primero"] := "Oldest first"
        m["Por nombre"] := "By name"
        m["Más largas primero"] := "Longest first"
        m["Micrófono predeterminado de Windows"] := "Windows default microphone"
        m["Probar el micrófono…"] := "Test the microphone…"
        m["Otro programa ya usa Ctrl+Alt+G"] := "Another program already uses Ctrl+Alt+G"
        m["¿Dónde se guardan las grabaciones?"] := "Where are recordings saved?"
        m["Ajustes (Ctrl+,)"] := "Settings (Ctrl+,)"
        m["Ordenar la lista"] := "Sort the list"
        m["Recortar (Ctrl+T)"] := "Trim (Ctrl+T)"
        m["Copiar el archivo (Ctrl+C)"] := "Copy the file (Ctrl+C)"
        m["Borrar (Supr)"] := "Delete (Del)"
        m["Más opciones"] := "More options"
        m["Cambiar el nombre (F2)"] := "Rename (F2)"
        m["Velocidad"] := "Speed"
        m["Poner o quitar una marca (M)"] := "Add or remove a marker (M)"
        m["Marca anterior, o el principio"] := "Previous marker, or the start"
        m["Marca siguiente"] := "Next marker"
        m["Atrasar (←)"] := "Back (←)"
        m["Adelantar (→)"] := "Forward (→)"
        m["Reproducir o pausar (Espacio)"] := "Play or pause (Space)"
        m["Acercar (rueda del mouse)"] := "Zoom in (mouse wheel)"
        m["Alejar"] := "Zoom out"
        m["Marcar este momento (M)"] := "Mark this moment (M)"
        m["Pausar o seguir (Espacio)"] := "Pause or resume (Space)"
        m["Detener y guardar (Ctrl+R)"] := "Stop and save (Ctrl+R)"
        m["Buscar"] := "Search"
        m["No hay grabaciones con ese nombre"] := "No recordings with that name"
        m["Todavía no hay grabaciones"] := "No recordings yet"
        m["Micrófono + PC"] := "Microphone + PC"
        m["Micrófono predeterminado"] := "Default microphone"
        m["Detener"] := "Stop"
        m["Grabar"] := "Record"
        m["Preparate…"] := "Get ready…"
        m["Nueva grabación"] := "New recording"
        m["¿Qué querés grabar?"] := "What do you want to record?"
        m["Tu voz"] := "Your voice"
        m["La PC"] := "The PC"
        m["Lo que se escucha"] := "What plays"
        m["Los dos juntos"] := "Both together"
        m["Llamadas y clases"] := "Calls and classes"
        m["Terminar"] := "Finish"
        m["Probar"] := "Test"
        m["Silenciado"] := "Muted"
        m["Volumen"] := "Volume"
        m["No se encontró ningún micrófono"] := "No microphone was found"
        m["Está saturando: bajá el volumen"] := "It's clipping: lower the volume"
        m["Hablá normal: la barra tiene que llegar cerca del medio"] := "Speak normally: the bar should reach about the middle"
        m["Tocá Probar para ver si el micrófono te escucha"] := "Click Test to see if the microphone hears you"
        m["Graba todo lo que suena en los parlantes o auriculares: videos, música, juegos y llamadas."] := "Records everything that plays on the speakers or headphones: videos, music, games and calls."
        m["Usá auriculares, así el micrófono no toma los parlantes."] := "Use headphones so the microphone doesn't pick up the speakers."
        m["Estéreo"] := "Stereo"
        m["Cambiar"] := "Change"
        m["En pausa"] := "Paused"
        m["Silencio: esperando que haya sonido"] := "Silence: waiting for sound"
        m["Grabando"] := "Recording"
        m["1 marca"] := "1 marker"
        m["Arrastrá los bordes. Con la rueda del mouse acercás."] := "Drag the edges. Zoom with the mouse wheel."
        m["Conservar"] := "Keep"
        m["Quitar"] := "Remove"
        m["Quitar la marca"] := "Remove the marker"
        m["No se puede abrir esta grabación"] := "This recording can't be opened"
        m["Formato"] := "Format"
        m["Liviano y se abre en cualquier lado. Recomendado"] := "Light and opens anywhere. Recommended"
        m["Lo aceptan hasta los aparatos más viejos"] := "Even the oldest devices accept it"
        m["El formato de Windows"] := "Windows' own format"
        m["Sin pérdida, ocupa la mitad que WAV"] := "Lossless, takes half the space of WAV"
        m["Sin comprimir: unos 11 MB por minuto en estéreo"] := "Uncompressed: about 11 MB per minute in stereo"
        m["Calidad"] := "Quality"
        m["Este formato siempre guarda la máxima"] := "This format always saves the maximum"
        m["En M4A el máximo de Windows es 192 kbps"] := "In M4A Windows' maximum is 192 kbps"
        m["Más calidad, archivos más grandes"] := "More quality, bigger files"
        m["Voz · 96 kbps"] := "Voice · 96 kbps"
        m["Buena · 128 kbps"] := "Good · 128 kbps"
        m["Alta · 192 kbps"] := "High · 192 kbps"
        m["Máxima · 320 kbps"] := "Maximum · 320 kbps"
        m["Canales"] := "Channels"
        m["Mono ocupa la mitad en WAV y alcanza para la voz"] := "Mono takes half the space in WAV and is enough for voice"
        m["Cuenta regresiva"] := "Countdown"
        m["Tiempo para prepararte antes de que empiece"] := "Time to get ready before it starts"
        m["3 segundos"] := "3 seconds"
        m["5 segundos"] := "5 seconds"
        m["10 segundos"] := "10 seconds"
        m["15 segundos"] := "15 seconds"
        m["30 segundos"] := "30 seconds"
        m["Detener sola"] := "Stop by itself"
        m["Para no olvidarte la grabación prendida"] := "So you don't leave it recording"
        m["A los 5 minutos"] := "After 5 minutes"
        m["A los 15 minutos"] := "After 15 minutes"
        m["A los 30 minutos"] := "After 30 minutes"
        m["A la hora"] := "After 1 hour"
        m["A las 2 horas"] := "After 2 hours"
        m["A las 3 horas"] := "After 3 hours"
        m["Saltear silencios"] := "Skip silences"
        m["Deja de grabar mientras no hay sonido y sigue sola"] := "Stops recording while there is no sound and resumes by itself"
        m["Grabar desde cualquier programa"] := "Record from any program"
        m["Ctrl+Alt+G empieza y detiene, aunque la ventana esté minimizada"] := "Ctrl+Alt+G starts and stops, even if the window is minimized"
        m["Archivos"] := "Files"
        m["Carpeta"] := "Folder"
        m["Cambiar…"] := "Change…"
        m["Abrir al terminar"] := "Open when done"
        m["Muestra la grabación recién hecha para escucharla"] := "Shows the new recording so you can listen to it"
        m["Reproducción"] := "Playback"
        m["Atrasar y adelantar"] := "Back and forward"
        m["Cuánto saltan los botones y las flechas"] := "How far the buttons and arrows jump"
        m["La ventana queda por encima de las demás"] := "The window stays above the others"
        p.Push(["^Se pierden los (.+) que grabaste\. No se puede recuperar\.$", "The $1 you recorded will be lost. It can't be recovered."])
        p.Push(["^Había (\d+) grabaciones sin terminar: se están recuperando$", "There were $1 unfinished recordings: recovering them"])
        p.Push(["^Marca (\d+) en (.+)$", "Marker $1 at $2"])
        p.Push(["^Marca en (.+)$", "Marker at $1"])
        p.Push(["^Se cortó la grabación: (.*)\. Lo grabado se guardó$", "The recording stopped: $1. What was recorded was saved"])
        p.Push(["^Llegó al límite de (\d+) minutos y se guardó$", "It reached the $1-minute limit and was saved"])
        p.Push(["^Windows no pudo guardar en (\w+): quedó en WAV$", "Windows couldn't save in $1: it was kept as WAV"])
        p.Push(["^Exportado: (.*)$", "Exported: $1"])
        p.Push(["^Se copiaron (\d+) archivos a tu carpeta$", "Copied $1 files to your folder"])
        p.Push(["^Está dañada, o tu Windows no reconoce ese tipo de audio (.*)$", "It's damaged, or your Windows doesn't recognize that kind of audio $1"])
        p.Push(["^La grabación queda en (.+)\. Si reemplazás la original, la anterior va a la Papelera de reciclaje\.$", "The recording will last $1. If you replace the original, the old one goes to the Recycle Bin."])
        p.Push(["^¿Borrar «(.*)»\?$", "Delete “$1”?"])
        p.Push(["^Exportar en (\w+)$", "Export as $1"])
        p.Push(["^Hoy (.+)$", "Today $1"])
        p.Push(["^Ayer (.+)$", "Yesterday $1"])
        p.Push(["^Guardando antes de cerrar… (.+)$", "Saving before closing… $1"])
        p.Push(["^Guardando… (.+)$", "Saving… $1"])
        p.Push(["^Abriendo… (.+)$", "Opening… $1"])
        p.Push(["^(\w+)( · \d+ kbps)? · (Mono|Estéreo)$", (m) => m[1] m[2] " · " (m[3] = "Mono" ? "Mono" : "Stereo")])
        p.Push(["^(\d+) marcas$", "$1 markers"])
        p.Push(["^Se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "They apply instantly and are saved.  ·  Version $1"])
        p.Push(["^(.+)  ·  (M4A|MP3|WMA|FLAC|WAV)$", (m) => Tr(m[1]) "  ·  " m[2]])
        p.Push(["^Acrílico de Windows (\d+) \(compilación (\d+)\)$", "Windows $1 acrylic (build $2)"])
        p.Push(["^Esta versión de Windows \(compilación (\d+)\) no lo tiene: se usa el propio$", "This Windows version (build $1) doesn't have it: the app's own glass is used"])
        p.Push(["^Listo: se actualizó a la versión (.+)$", "Done: updated to version $1"])
        p.Push(["^GitHub no respondió bien \((.+)\)\. Probá más tarde$", "GitHub didn't respond properly ($1). Try again later"])
        p.Push(["^Hay una versión nueva, la (.+)\. Tocá el botón de arriba para actualizar$", "Version $1 is out. Click the button at the top to update"])
        p.Push(["^Versión (.+) disponible$", "Version $1 available"])
        p.Push(["^Versión (.+)$", "Version $1"])
        p.Push(["^Última búsqueda: (.+)$", "Last check: $1"])
        p.Push(["^Actualizar a la (.+)$", "Update to $1"])
        p.Push(["^Algo falló y quedó anotado: (.*)$", "Something went wrong and was logged: $1"])
        p.Push(["^Los cambios se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "Changes apply instantly and are saved.  ·  Version $1"])
        m["Tiempo BX"] := "Weather BX"
        m["Abrir Tiempo"] := "Open Weather"
        m["Actualizar"] := "Refresh"
        m["Salir"] := "Exit"
        m["Pronóstico"] := "Forecast"
        m["Calidad del aire"] := "Air quality"
        m["Ciudades"] := "Cities"
        m["Tu ubicación"] := "Your location"
        m["tu ubicación"] := "your location"
        m["Mi ubicación"] := "My location"
        m["Ver el pronóstico"] := "See the forecast"
        m["Hacerla la principal"] := "Make it the main one"
        m["Quitar"] := "Remove"
        m["Elegí tu ciudad"] := "Choose your city"
        m["Buscala por el nombre o usá la ubicación de Windows."] := "Search for it by name or use the Windows location."
        m["Buscar ciudad"] := "Search city"
        m["Usar mi ubicación"] := "Use my location"
        m["Trayendo el pronóstico…"] := "Getting the forecast…"
        m["Todavía no hay datos"] := "No data yet"
        m["Open-Meteo responde en unos segundos."] := "Open-Meteo answers in a few seconds."
        m["Reintentar"] := "Try again"
        m["Actualizando…"] := "Refreshing…"
        m["Actualizado a las {}"] := "Updated at {}"
        m["Sensación térmica {}"] := "Feels like {}"
        m["Máx."] := "High"
        m["Mín."] := "Low"
        m["Viento"] := "Wind"
        m["Ráfagas de {}"] := "Gusts of {}"
        m["Humedad"] := "Humidity"
        m["Lluvia hoy"] := "Rain today"
        m["Índice UV"] := "UV index"
        m["Presión"] := "Pressure"
        m["Nubes"] := "Clouds"
        m["Visibilidad {} km"] := "Visibility {} km"
        m["Presión {} hPa"] := "Pressure {} hPa"
        m["Sol"] := "Sun"
        m["Se pone a las {}"] := "Sets at {}"
        m["Próximas 24 horas"] := "Next 24 hours"
        m["Próximos días"] := "Next days"
        m["Ahora"] := "Now"
        m["Hoy"] := "Today"
        m["Mañana"] := "Tomorrow"
        m["hoy"] := "today"
        m["mañana"] := "tomorrow"
        m["Bajo"] := "Low"
        m["Moderado"] := "Moderate"
        m["Alto"] := "High"
        m["Muy alto"] := "Very high"
        m["Extremo"] := "Extreme"
        m["Datos del tiempo: Open-Meteo.com (CC BY 4.0)"] := "Weather data: Open-Meteo.com (CC BY 4.0)"
        m["Datos: Open-Meteo.com, con CAMS (Copernicus)"] := "Data: Open-Meteo.com, with CAMS (Copernicus)"
        m["Sin datos de calidad del aire"] := "No air quality data"
        m["Open-Meteo no tiene datos para este lugar en este momento."] := "Open-Meteo has no data for this place right now."
        m["Índice europeo (0 a 100+)  ·  Índice de EE. UU.: {}"] := "European index (0 to 100+)  ·  US index: {}"
        m["Contaminantes"] := "Pollutants"
        m["Partículas finas"] := "Fine particles"
        m["Partículas"] := "Particles"
        m["Ozono"] := "Ozone"
        m["Dióxido de nitrógeno"] := "Nitrogen dioxide"
        m["Dióxido de azufre"] := "Sulphur dioxide"
        m["Monóxido de carbono"] := "Carbon monoxide"
        m["Polen"] := "Pollen"
        m["Aliso"] := "Alder"
        m["Abedul"] := "Birch"
        m["Pastos"] := "Grass"
        m["Artemisa"] := "Mugwort"
        m["Olivo"] := "Olive"
        m["Ambrosía"] := "Ragweed"
        m["granos/m³"] := "grains/m³"
        m["Buena"] := "Good"
        m["Aceptable"] := "Fair"
        m["Moderada"] := "Moderate"
        m["Mala"] := "Poor"
        m["Muy mala"] := "Very poor"
        m["Pésima"] := "Extremely poor"
        m["El aire está limpio."] := "The air is clean."
        m["Está bien para estar afuera."] := "It's fine to be outside."
        m["Las personas sensibles pueden notar molestias."] := "Sensitive people may feel discomfort."
        m["Mejor evitar el ejercicio intenso al aire libre."] := "Better to avoid hard exercise outdoors."
        m["Conviene quedarse adentro si es posible."] := "Stay indoors if you can."
        m["Evitá estar afuera."] := "Avoid being outside."
        m["La primera es la principal: la del ícono junto a la hora y la de los avisos."] := "The first one is the main one: it's used for the icon by the clock and for alerts."
        m["Buscar una ciudad"] := "Search for a city"
        m["Buscando…"] := "Searching…"
        m["No se encontró ningún lugar con ese nombre"] := "No place was found with that name"
        m["Todavía no agregaste ninguna ciudad."] := "You haven't added any city yet."
        m["Principal"] := "Main"
        m["Trayendo…"] := "Getting…"
        m["Sin datos"] := "No data"
        m["Clic derecho en una ciudad para hacerla la principal o quitarla."] := "Right-click a city to make it the main one or remove it."
        m["Es la ciudad principal: la del ícono y los avisos"] := "It's now the main city: used for the icon and alerts"
        m["Buscando tu ubicación…"] := "Finding your location…"
        m["No se pudo saber dónde estás"] := "Your location couldn't be found"
        m["Prendé la ubicación en Configuración de Windows > Privacidad y seguridad > Ubicación, también «Permitir que las aplicaciones de escritorio accedan a la ubicación». O buscá tu ciudad por el nombre."] := "Turn on location in Windows Settings > Privacy & security > Location, including “Let desktop apps access your location”. Or search for your city by name."
        m["Windows tardó demasiado en responder. Probá de nuevo o buscá tu ciudad por el nombre."] := "Windows took too long to answer. Try again or search for your city by name."
        m["No se pudo buscar: revisá la conexión"] := "Couldn't search: check your connection"
        m["Sin conexión con Open-Meteo. Se muestra lo último que se trajo."] := "Can't reach Open-Meteo. Showing the last data received."
        m["Open-Meteo respondió algo que no se pudo leer"] := "Open-Meteo sent something that couldn't be read"
        m["no se encontró el servidor. ¿Hay internet?"] := "the server wasn’t found. Are you online?"
        m["no se pudo conectar"] := "couldn’t connect"
        m["se cortó la conexión"] := "the connection dropped"
        m["tardó demasiado"] := "it took too long"
        m["falló la conexión segura. ¿La fecha y hora de Windows están bien?"] := "the secure connection failed. Is the Windows date and time right?"
        m["código"] := "code"
        m["Open-Meteo respondió con un error: "] := "Open-Meteo answered with an error: "
        m["Sin conexión con Open-Meteo: "] := "Can’t reach Open-Meteo: "
        m["¿Te avisamos cuando va a llover?"] := "Should we tell you when it's going to rain?"
        m["Por ejemplo: «Va a llover hoy a las 17:30». El aviso sale junto a la hora de Windows, aunque la ventana esté cerrada. Lo podés cambiar en Ajustes."] := "For example: “It's going to rain today at 17:30”. The alert shows up by the Windows clock, even with the window closed. You can change this in Settings."
        m["Sí, avisarme"] := "Yes, tell me"
        m["No, gracias"] := "No, thanks"
        m["Va a llover {} a las {}"] := "It's going to rain {} at {}"
        m["Se esperan tormentas {} a las {}"] := "Storms expected {} at {}"
        m["{} % de probabilidad"] := "{} % chance"
        m["Sigue junto a la hora para avisarte si va a llover. Para cerrarlo del todo, usá «Salir» en este ícono."] := "It stays by the clock to tell you if it's going to rain. To close it completely, use “Exit” on this icon."
        m["Unidades"] := "Units"
        m["Temperatura"] := "Temperature"
        m["Celsius o Fahrenheit"] := "Celsius or Fahrenheit"
        m["Velocidad del viento"] := "Wind speed"
        m["nudos"] := "knots"
        m["Lluvia"] := "Rain"
        m["Cuánta agua cae"] := "How much water falls"
        m["pulgadas"] := "inches"
        m["Avisos"] := "Alerts"
        m["Avisar si va a llover"] := "Alert me if it's going to rain"
        m["Mira las próximas 12 horas de la ciudad principal. Ejemplo: «Va a llover hoy a las 17:30»"] := "Checks the next 12 hours for the main city. Example: “It's going to rain today at 17:30”"
        m["Temperatura junto a la hora"] := "Temperature by the clock"
        m["El ícono muestra los grados. Al cerrar la ventana sigue ahí para los avisos"] := "The icon shows the temperature. When you close the window it stays there for alerts"
        m["Abrir con Windows"] := "Start with Windows"
        m["Arranca escondido junto a la hora, para avisarte aunque no lo abras"] := "Starts hidden by the clock, so it can alert you even if you don't open it"
        m["Actualizar el pronóstico"] := "Refresh the forecast"
        m["Cada cuánto se trae de nuevo"] := "How often it's fetched again"
        m["Cada {} minutos"] := "Every {} minutes"
        m["Cada 1 hora"] := "Every hour"
        m["Cada {} horas"] := "Every {} hours"
        m["Usar la ubicación de Windows"] := "Use the Windows location"
        m["La primera vez, para elegir tu ciudad sola. Se manda redondeada a 1 km"] := "The first time, to choose your city by itself. It's sent rounded to 1 km"
        m["Los datos vienen de Open-Meteo.com (licencia CC BY 4.0). El nombre del lugar de tu ubicación, de OpenStreetMap."] := "Data comes from Open-Meteo.com (CC BY 4.0 license). The place name for your location comes from OpenStreetMap."
        m["Despejado"] := "Clear"
        m["Mayormente despejado"] := "Mostly clear"
        m["Parcialmente nublado"] := "Partly cloudy"
        m["Nublado"] := "Cloudy"
        m["Niebla"] := "Fog"
        m["Niebla con escarcha"] := "Freezing fog"
        m["Llovizna leve"] := "Light drizzle"
        m["Llovizna"] := "Drizzle"
        m["Llovizna intensa"] := "Heavy drizzle"
        m["Llovizna helada"] := "Freezing drizzle"
        m["Llovizna helada intensa"] := "Heavy freezing drizzle"
        m["Lluvia leve"] := "Light rain"
        m["Lluvia intensa"] := "Heavy rain"
        m["Lluvia helada"] := "Freezing rain"
        m["Lluvia helada intensa"] := "Heavy freezing rain"
        m["Nevada leve"] := "Light snow"
        m["Nevada"] := "Snow"
        m["Nevada intensa"] := "Heavy snow"
        m["Granos de nieve"] := "Snow grains"
        m["Chaparrones leves"] := "Light showers"
        m["Chaparrones"] := "Showers"
        m["Chaparrones fuertes"] := "Heavy showers"
        m["Nevadas leves"] := "Light snow showers"
        m["Nevadas fuertes"] := "Heavy snow showers"
        m["Tormenta"] := "Thunderstorm"
        m["Tormenta con granizo"] := "Thunderstorm with hail"
        m["Tormenta fuerte con granizo"] := "Severe thunderstorm with hail"
        m["Pronóstico (F5)"] := "Forecast (F5)"
        m["Actualizar (F5)"] := "Refresh (F5)"
        m["Buscar ciudad (Ctrl+F)"] := "Search city (Ctrl+F)"
        m["Buscar una ciudad, por ejemplo: Córdoba, Argentina"] := "Search for a city, for example: Madrid, Spain"
        m["Tocá un día para ver el detalle"] := "Click a day to see the details"
        m["Volver"] := "Back"
        m["Día siguiente"] := "Next day"
        m["Día anterior"] := "Previous day"
        m["Sensación térmica entre {} y {}"] := "Feels like between {} and {}"
        m["en {} h"] := "over {} h"
        m["Horas de sol"] := "Sunshine"
        m["de {} de luz"] := "of {} of daylight"
        m["Hora por hora"] := "Hour by hour"
        m["No hay datos por hora para este día"] := "There is no hourly data for this day"
        m["Probabilidad"] := "Chance"
        m["Milímetros"] := "Millimeters"
        m["Viento ({})"] := "Wind ({})"
        m["Ráfagas"] := "Gusts"
        m["La flecha muestra hacia dónde sopla"] := "The arrow shows where it blows"
        m["Humedad relativa"] := "Relative humidity"
        m["Presión a nivel del mar (hPa)"] := "Sea-level pressure (hPa)"
        m["Probabilidad de lluvia"] := "Chance of rain"
        m["No hay datos de polen para este lugar. Open-Meteo solo los tiene para Europa."] := "There is no pollen data for this place. Open-Meteo only has it for Europe."
        p.Push(["^(\d+) %$", "$1 %"])
    }
}
; ══════════════════════════ APLICACIÓN ════════════════════════════════

; ══════════════════════════ JSON ══════════════════════════════════════
; Lee el JSON que devuelve Open-Meteo: objetos como Map, listas como Array.
class Json {
    static Lee(s) {
        i := 1, v := this.Valor(s, &i)
        return v
    }
    static Blanco(s, &i) {
        while (i <= StrLen(s) && InStr(" `t`r`n", SubStr(s, i, 1)))
            i++
    }
    static Valor(s, &i) {
        this.Blanco(s, &i), c := SubStr(s, i, 1)
        switch c {
            case "{":
                m := Map(), i++, this.Blanco(s, &i)
                if (SubStr(s, i, 1) = "}")
                    return (i++, m)
                loop {
                    this.Blanco(s, &i), k := this.Texto(s, &i), this.Blanco(s, &i), i++    ; «:»
                    m[k] := this.Valor(s, &i), this.Blanco(s, &i), c := SubStr(s, i++, 1)
                    if (c = "}")
                        return m
                }
            case "[":
                a := [], i++, this.Blanco(s, &i)
                if (SubStr(s, i, 1) = "]")
                    return (i++, a)
                loop {
                    a.Push(this.Valor(s, &i)), this.Blanco(s, &i), c := SubStr(s, i++, 1)
                    if (c = "]")
                        return a
                }
            case "`"": return this.Texto(s, &i)
            case "t": return (i += 4, true)
            case "f": return (i += 5, false)
            case "n": return (i += 4, "")
            default:
                RegExMatch(s, "-?[\d.]+(?:[eE][-+]?\d+)?", &m, i), i += m.Len
                return m[0] + 0
        }
    }
    static Texto(s, &i) {
        i++, r := ""
        loop {
            j := RegExMatch(s, "[`"\\]", &m, i)
            if !j
                return r SubStr(s, i)
            r .= SubStr(s, i, j - i), i := j + 1
            if (m[0] = "`"")
                return r
            e := SubStr(s, i, 1), i++
            switch e {
                case "n": r .= "`n"
                case "t": r .= "`t"
                case "r": r .= "`r"
                case "b", "f": r .= ""
                case "u": r .= Chr(Integer("0x" SubStr(s, i, 4))), i += 4
                default: r .= e
            }
        }
    }
}

; ══════════════════════════ INTERNET ══════════════════════════════════
; Pedidos sin trabar la ventana: se pregunta cada tanto si ya llegó la respuesta.
class Red {
    ; WinHTTP: no usa la caché de Internet Explorer (siempre el pronóstico nuevo) y avisa bien cuando no hay conexión
    static vivos := [], fn := 0
    static Pide(url, alLlegar) {                            ; alLlegar(estado, texto)
        try {
            x := ComObject("WinHttp.WinHttpRequest.5.1"), x.Open("GET", url, true)
            x.SetTimeouts(10000, 10000, 15000, 30000)
            x.SetRequestHeader("User-Agent", "TiempoBX/" App.version " (+https://github.com/EsqueletonBX/Tiempo-BX)")
            x.SetRequestHeader("Accept", "application/json")
            x.Send()
        } catch as e {
            SetTimer(() => alLlegar.Call(0, e.Message), -1)
            return
        }
        this.vivos.Push({x: x, fn: alLlegar, t0: A_TickCount, url: url})
        if !this.fn
            this.fn := ObjBindMethod(this, "Mira")
        SetTimer(this.fn, 100)
    }
    static Mira() {
        listos := [], i := this.vivos.Length
        while (i >= 1) {
            q := this.vivos[i], listo := false, st := 0, tx := ""
            try listo := q.x.WaitForResponse(0)
            catch as e                                      ; sin conexión, nombre que no se encuentra, etc.
                listo := true, tx := e.Message
            if listo {
                try st := q.x.Status
                try tx := q.x.ResponseText
                this.vivos.RemoveAt(i), listos.Push([q, st, tx])
            } else if (A_TickCount - q.t0 > 45000) {
                try q.x.Abort()
                this.vivos.RemoveAt(i), listos.Push([q, 0, "timeout"])
            }
            i--
        }
        if !this.vivos.Length
            SetTimer(this.fn, 0)
        for r in listos                                     ; después de ordenar la lista: si una falla, las demás igual llegan
            try r[1].fn.Call(r[2], r[3])
            catch as e
                App.Anota("Al procesar " SubStr(r[1].url, 1, 60) "…: " e.Message " L" e.Line)
    }
    static Cod(s) {                                         ; para poner un texto en una dirección web
        r := "", b := Buffer(StrPut(s, "UTF-8")), StrPut(s, b, "UTF-8")
        loop b.Size - 1 {
            c := NumGet(b, A_Index - 1, "uchar")
            r .= (c >= 0x30 && c <= 0x39 || c >= 0x41 && c <= 0x5A || c >= 0x61 && c <= 0x7A || c = 0x2D || c = 0x2E || c = 0x5F) ? Chr(c) : Format("%{:02X}", c)
        }
        return r
    }
}

; ══════════════════════════ UBICACIÓN DE WINDOWS ══════════════════════
; Windows.Devices.Geolocation.Geolocator. Funciona si la ubicación está prendida en
; Configuración > Privacidad > Ubicación (también la de las aplicaciones de escritorio).
class Geo {
    static op := 0, fn := 0, alLlegar := 0, t0 := 0
    static Pide(alLlegar) {                                 ; alLlegar(lat, lon) o alLlegar("", "motivo")
        this.Corta(), this.alLlegar := alLlegar
        try {
            n := "Windows.Devices.Geolocation.Geolocator", hs := 0
            DllCall("combase\WindowsCreateString", "wstr", n, "uint", StrLen(n), "ptr*", &hs, "uint")
            ins := 0, r := DllCall("combase\RoActivateInstance", "ptr", hs, "ptr*", &ins, "uint")
            DllCall("combase\WindowsDeleteString", "ptr", hs)
            if (r || !ins)
                return alLlegar("", "no")
            gl := ComObjQuery(ins, "{A9C3BF62-4524-4989-8AA9-DE019D2E551F}"), ObjRelease(ins)
            op := 0, ComCall(13, gl, "ptr*", &op)          ; GetGeopositionAsync
            this.op := op, this.t0 := A_TickCount, this.gl := gl
        } catch
            return alLlegar("", "no")
        if !this.fn
            this.fn := ObjBindMethod(this, "Mira")
        SetTimer(this.fn, 200)
    }
    static Mira() {
        if !this.op
            return SetTimer(this.fn, 0)
        st := 0
        try {
            inf := ComObjQuery(this.op, "{00000036-0000-0000-C000-000000000046}"), ComCall(7, inf, "uint*", &st)     ; IAsyncInfo.Status
        } catch
            st := 3
        if (st = 0 && A_TickCount - this.t0 < 20000)
            return
        f := this.alLlegar, op := this.op, this.op := 0, SetTimer(this.fn, 0)
        if (st != 1)
            return (ObjRelease(op), f.Call("", st = 0 ? "tarda" : "apagada"))
        lat := lon := ""
        try {
            pos := 0, ComCall(8, op, "ptr*", &pos)          ; GetResults → Geoposition
            co := 0, ComCall(6, pos, "ptr*", &co)           ; Coordinate
            ComCall(6, co, "double*", &la := 0), ComCall(7, co, "double*", &lo := 0), lat := la, lon := lo
            ObjRelease(co), ObjRelease(pos)
        }
        ObjRelease(op)
        f.Call(lat, lat = "" ? "apagada" : lon)
    }
    static Corta() {
        if this.op
            try ObjRelease(this.op)
        this.op := 0
    }
}

; ══════════════════════════ DIBUJOS DEL CIELO ═════════════════════════
; Códigos WMO de Open-Meteo: 0 despejado · 1-3 nubes · 45-48 niebla · 51-57 llovizna
; 61-67 lluvia · 71-77 nieve · 80-82 chaparrones · 85-86 nevadas · 95-99 tormenta
class Cielo {
    static Nombre(c) {
        static n := Map(0, "Despejado", 1, "Mayormente despejado", 2, "Parcialmente nublado", 3, "Nublado", 45, "Niebla", 48, "Niebla con escarcha"
            , 51, "Llovizna leve", 53, "Llovizna", 55, "Llovizna intensa", 56, "Llovizna helada", 57, "Llovizna helada intensa"
            , 61, "Lluvia leve", 63, "Lluvia", 65, "Lluvia intensa", 66, "Lluvia helada", 67, "Lluvia helada intensa"
            , 71, "Nevada leve", 73, "Nevada", 75, "Nevada intensa", 77, "Granos de nieve", 80, "Chaparrones leves", 81, "Chaparrones", 82, "Chaparrones fuertes"
            , 85, "Nevadas leves", 86, "Nevadas fuertes", 95, "Tormenta", 96, "Tormenta con granizo", 99, "Tormenta fuerte con granizo")
        return n.Has(c) ? n[c] : "Sin datos"
    }
    static Llueve(c) => c >= 51 && c <= 67 || c >= 80 && c <= 82 || c >= 95
    static Dibuja(c, dia, x, y, s) {                        ; s: lado del cuadrado
        if Gfx.Fuera(x, y, s, s)
            return
        k := s / 64, P := Tema.P
        nube := P.oscuro ? 0xFFE6EBF2 : 0xFFF4F6FA, gris := P.oscuro ? 0xFFA9B3C1 : 0xFFB8C2CF, borde := P.oscuro ? 0 : 0x30000000
        sol := 0xFFFFC23D, luna := 0xFFE9E3C9, agua := 0xFF4AA3FF, hielo := 0xFFBFE3FF
        astro := (cx, cy, r) => dia ? this.Sol(x + cx * k, y + cy * k, r * k, sol) : this.Luna(x + cx * k, y + cy * k, r * k, luna)
        switch {
            case c = 0: astro(32, 32, 15)
            case c = 1: astro(30, 30, 14), this.Nube(x + 30 * k, y + 40 * k, 0.55 * k, nube, borde)
            case c = 2: astro(24, 24, 13), this.Nube(x + 34 * k, y + 38 * k, 0.8 * k, nube, borde)
            case c = 3: this.Nube(x + 22 * k, y + 26 * k, 0.62 * k, gris, borde), this.Nube(x + 34 * k, y + 36 * k, 0.85 * k, nube, borde)
            case c = 45 || c = 48:
                this.Nube(x + 32 * k, y + 26 * k, 0.75 * k, gris, borde)
                loop 3
                    Gfx.Linea(x + (12 + A_Index * 2) * k, y + (38 + A_Index * 7) * k, x + (52 - A_Index * 2) * k, y + (38 + A_Index * 7) * k, gris, 3 * k)
            case c >= 71 && c <= 77 || c = 85 || c = 86:
                this.Nube(x + 32 * k, y + 26 * k, 0.8 * k, c >= 75 || c = 86 ? gris : nube, borde)
                for pt in [[20, 46], [32, 50], [44, 46], [26, 56], [38, 57]]
                    Gfx.Punto(x + pt[1] * k, y + pt[2] * k, 2.6 * k, hielo)
            case c >= 95:
                this.Nube(x + 32 * k, y + 24 * k, 0.82 * k, gris, borde)
                Gfx.Poli([x + 34 * k, y + 34 * k, x + 24 * k, y + 48 * k, x + 31 * k, y + 48 * k, x + 27 * k, y + 60 * k, x + 41 * k, y + 43 * k, x + 34 * k, y + 43 * k, x + 39 * k, y + 34 * k], sol)
                if (c >= 96)
                    Gfx.Punto(x + 18 * k, y + 52 * k, 2.6 * k, hielo), Gfx.Punto(x + 48 * k, y + 54 * k, 2.6 * k, hielo)
            default:                                        ; llovizna, lluvia y chaparrones
                if (c >= 80 && dia)
                    this.Sol(x + 20 * k, y + 18 * k, 10 * k, sol)
                this.Nube(x + 32 * k, y + 26 * k, 0.8 * k, c = 65 || c = 67 || c = 82 ? gris : nube, borde)
                n := c = 51 || c = 61 || c = 80 ? 2 : c = 53 || c = 63 || c = 81 || c = 56 || c = 66 ? 3 : 4, hel := c = 56 || c = 57 || c = 66 || c = 67
                loop n {
                    cx := 32 + (A_Index - (n + 1) / 2) * 10
                    Gfx.Linea(x + (cx + 2) * k, y + 44 * k, x + (cx - 3) * k, y + 56 * k, hel ? hielo : agua, 3.2 * k)
                }
        }
    }
    static Sol(cx, cy, r, c) {
        Gfx.Punto(cx, cy, r * 0.62, c)
        loop 8 {
            a := (A_Index - 1) * 0.785398
            Gfx.Linea(cx + Cos(a) * r * 0.82, cy + Sin(a) * r * 0.82, cx + Cos(a) * r * 1.12, cy + Sin(a) * r * 1.12, c, Max(1.4, r * 0.13))
        }
    }
    static Luna(cx, cy, r, c) {                             ; media luna: un círculo al que otro círculo le come un pedazo
        rr := r * 0.82, a := 0, b := 0, rg := 0
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &a), DllCall("gdiplus\GdipAddPathEllipse", "ptr", a, "float", cx - rr, "float", cy - rr, "float", rr * 2, "float", rr * 2)
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &b), DllCall("gdiplus\GdipAddPathEllipse", "ptr", b, "float", cx - rr * 0.35, "float", cy - rr * 1.25, "float", rr * 1.9, "float", rr * 1.9)
        DllCall("gdiplus\GdipCreateRegionPath", "ptr", a, "ptr*", &rg), DllCall("gdiplus\GdipCombineRegionPath", "ptr", rg, "ptr", b, "int", 4)   ; Exclude
        DllCall("gdiplus\GdipFillRegion", "ptr", Gfx.g, "ptr", Gfx.Pincel(c), "ptr", rg)
        DllCall("gdiplus\GdipDeleteRegion", "ptr", rg), DllCall("gdiplus\GdipDeletePath", "ptr", a), DllCall("gdiplus\GdipDeletePath", "ptr", b)
    }
    static Nube(cx, cy, k, c, borde) {                      ; centrada en (cx, cy); k: escala
        for q in [[-14, 4, 11], [0, -3, 15], [14, 4, 11]]
            Gfx.Punto(cx + q[1] * k, cy + q[2] * k, q[3] * k, c)
        Gfx.Caja(cx - 25 * k, cy + 2 * k, 50 * k, 13 * k, 6.5 * k, c)
    }
}

; ══════════════════════════ APLICACIÓN ═════════════════════════════
class App {
    static letraGruesa := true, letraTam := 115, letraPeso := 1, letraPesosT := ["Semi negrita", "Negrita", "Extra negrita"]                     ; «letra más gruesa» y «tamaño de la letra» (1.2.0)
    static letraTams := [80, 85, 90, 95, 100, 105, 110, 115, 120, 125, 130, 135, 140], letraTamsT := ["80 %", "85 %", "90 %", "95 %", "100 %", "105 %", "110 %", "115 %", "120 %", "125 %", "130 %", "135 %", "140 %"]
    static nombre := "Tiempo BX", version := "1.1.0", dir := A_AppData "\TiempoBX", interno := "TiempoBX·Principal"
    static vista := "edit", eds := Map(), foco := "", hits := [], hitsN := [], clips := [], sobre := "", presion := ""
    static anim := Map(), scr := Map(), lim := Map(), limV := Map(), pop := 0, dlg := 0, avisoT := "", parpadeo := true, fijada := false
    static activa := true, arrastre := 0, tPrev := 0, cursorI := false, hwnd := 0, maxi := false, mx := 0, my := 0, dt := 16
    static sigue := false, animando := false, escUsada := 0, pintando := false, repinta := false, sucio := "todo", previo := "", rects := Map(), zona := 0
    static animV := true, escala := 100, dpi := 96, listo := false
    static vh := 0, pc := false, alSoltar := 0                ; piezas que usa el marco común (acá no hay video)
    ; ajustes
    static uTemp := "c", uViento := "kmh", uLluvia := "mm", avisos := true, bandeja := true, inicio := true, cada := 30, usarUbic := true, preguntado := false, idioma := ""
    ; datos
    static ciudades := [], sel := 1, datos := Map(), pidiendo := Map(), sinRed := "", sec := "hoy", busq := [], buscando := false, buscaT := 0, avisados := Map(), intento := Map(), dia := 0, tipoG := "temp"
    static Fallo(e, modo) {
        try FileAppend(A_Now "  " this.version "  " Type(e) ": " e.Message " | " e.Extra " | " e.What " L" e.Line "`n", this.dir "\errores.txt", "UTF-8")
        this.pintando := false, this.clips := []
        try SetTimer(() => this.Refresca(), -50)
        try this.Aviso("Algo falló y quedó anotado: " e.Message)
        return 1
    }
    static Anota(t) {
        try FileAppend(A_Now "  " this.version "  " t "`n", this.dir "\errores.txt", "UTF-8")
    }

    ; ── Arranque ───────────────────────────────────────────────────────
    static Start() {
        if (!DirExist(this.dir) && DirExist(A_AppData "\TiempoModerno"))       ; antes se llamaba Tiempo Moderno: las ciudades y los ajustes pasan al nombre nuevo
            try DirMove(A_AppData "\TiempoModerno", this.dir)
        try DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
        fondo := false
        for a in A_Args
            fondo := fondo || a = "/fondo"
        if this.PasaAOtra()
            ExitApp()
        WinSetTitle(this.interno, A_ScriptHwnd), OnMessage(0x4A, ObjBindMethod(this, "MCopia"))
        OnError(ObjBindMethod(this, "Fallo")), DirCreate(this.dir), this.Lee(), Gfx.Init()
        Gfx.fam["d"] := Gfx.Familia(["Segoe UI Variable Display Light", "Segoe UI Light", "Segoe UI Semilight", "Segoe UI", "Tahoma", "Arial"], &hay)
        this.gui := Gui("+Caption +Resize +MinimizeBox +MaximizeBox -DPIScale +0x02000000", Tr(this.nombre))
        this.gui.BackColor := "000000", this.hwnd := this.gui.Hwnd
        dpi := 0
        try dpi := DllCall("GetDpiForWindow", "ptr", this.hwnd, "uint")
        this.dpi := dpi ? dpi : A_ScreenDPI, Gfx.esc := this.dpi / 96 * this.escala / 100
        for par in [[0x0F, "MPinta"], [0x14, "MBorra"], [0x83, "MCalcula"], [0x84, "MZona"], [0x86, "MActivaNC"], [0x24, "MLimites"], [0x46, "MUbica"], [0x47, "MPosCambiada"], [0x85, "MSinMarco"], [0xAE, "MSinMarco"], [0xAF, "MSinMarco"], [0x112, "MSistema"], [0x03, "MMovida"], [0x05, "MTam"], [0x06, "MActiva"]
            , [0x200, "MMueve"], [0x2A3, "MSale"], [0x2A2, "MSale"], [0x201, "MBaja"], [0x203, "MBaja"], [0x202, "MSube"], [0x204, "MDer"], [0x20A, "MRueda"]
            , [0xA0, "MNcMueve"], [0xA1, "MNcBaja"], [0xA2, "MNcSube"], [0xA3, "MNcBaja"], [0x100, "MTecla"], [0x104, "MTecla"], [0x102, "MLetra"]
            , [0x20, "MCursor"], [0x0C, "MSinRepinte"], [0x80, "MSinRepinte"], [0x2E0, "MDpi"], [0x1A, "MCambio"], [0x215, "MSuelta"], [0x218, "MEnergia"]]
            OnMessage(par[1], ObjBindMethod(this, par[2]), 3)
        this.Cubre(true)
        this.gui.OnEvent("Close", (*) => (this.Cierra(), 1))
        OnExit(ObjBindMethod(this, "Sale"))
        for k in ["busca", "ciudad"]
            this.eds[k] := Ed()
        Tema.Aplica(this.hwnd), this.Icono()
        if this.fijada
            WinSetAlwaysOnTop(1, this.hwnd)
        for k, m in Map("fCuadro", "Refresca", "fAnima", "Anima", "fAviso", "FinAviso", "fAyuda", "Ayuda", "fMira", "Mira", "fTurno", "Turno", "fBusca", "BuscaYa")
            this.%k% := ObjBindMethod(this, m)
        this.gui.Show("Hide")
        MonitorGetWorkArea(, &ml, &mt, &mr, &mb), w := Min(this.anchoIni, mr - ml), h := Min(this.altoIni, mb - mt)
        DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", ml + (mr - ml - w) // 2, "int", mt + (mb - mt - h) // 2, "int", w, "int", h, "uint", 0x34)
        this.LeeDatos(), this.listo := true, this.PonBandeja(), this.PonInicio()
        if !fondo
            this.Presenta(this.maxIni), DllCall("SetForegroundWindow", "ptr", this.hwnd)
        SetTimer(ObjBindMethod(this, "Late"), 530), SetTimer(this.fTurno, 60000), Actualiza.Ini("TiempoBX")
        SetTimer(() => this.Arranca(fondo), -300)
    }
    static Arranca(fondo) {                                 ; la primera vez: idioma, avisos y ciudad
        if (!fondo && this.idioma = "")
            return this.EligeIdioma()
        if (!fondo && !this.preguntado)
            return this.PreguntaAvisos()
        if !this.ciudades.Length {
            if this.usarUbic
                this.Ubicame(true)
            if !fondo
                this.sec := "ciudades", this.vista := "edit", this.foco := "ciudad", this.Refresca()
            return
        }
        this.Turno(true)
    }
    static EligeIdioma() {
        a := [["Español", () => this.PonIdioma(1)], ["English", () => this.PonIdioma(2)]]
        if (Lengua.Sistema() = "en")
            a := [a[2], a[1]]
        this.Pregunta("Idioma · Language", "Elegí el idioma del programa. Lo podés cambiar en Ajustes.`nChoose the language for the app. You can change it in Settings.", a)
    }
    static PonIdioma(i) {
        this.idioma := Lengua.codigos[i], Lengua.Pon(this.idioma), this.GuardaCfg(), WinSetTitle(Tr(this.nombre), this.hwnd), this.PonBandeja(), this.Refresca()
        if !this.preguntado
            SetTimer(() => this.Arranca(false), -200)
    }
    static PreguntaAvisos() {
        this.Pregunta("¿Te avisamos cuando va a llover?", "Por ejemplo: «Va a llover hoy a las 17:30». El aviso sale junto a la hora de Windows, aunque la ventana esté cerrada. Lo podés cambiar en Ajustes."
            , [["Sí, avisarme", () => this.PonAvisos(true)], ["No, gracias", () => this.PonAvisos(false)]])
    }
    static PonAvisos(si) {
        this.avisos := si, this.preguntado := true, this.GuardaCfg()
        SetTimer(() => this.Arranca(false), -200)
    }
    static PuedeCerrar() {
        if this.dlg
            this.Aviso("Primero respondé la pregunta que está abierta")
        return !this.dlg
    }
    static CierraYa() => ExitApp()
    static PasaAOtra() {
        DllCall("CreateMutexW", "ptr", 0, "int", 0, "wstr", "TiempoBX_Unico", "ptr")
        if (A_LastError != 183)
            return false
        h := 0
        loop 50 {
            if (h := DllCall("FindWindowW", "wstr", "AutoHotkey", "wstr", this.interno, "ptr"))
                break
            Sleep(100)
        }
        fondo := false
        for a in A_Args
            fondo := fondo || a = "/fondo"
        if (h && !fondo) {
            DllCall("GetWindowThreadProcessId", "ptr", h, "uint*", &pid := 0), DllCall("AllowSetForegroundWindow", "uint", pid)
            cd := Buffer(24, 0), NumPut("ptr", 0x54494D50, cd, 0)
            DllCall("SendMessageTimeoutW", "ptr", h, "uint", 0x4A, "ptr", 0, "ptr", cd, "uint", 2, "uint", 5000, "ptr*", 0)
        }
        return true
    }
    static MCopia(w, l, m, h) {
        if (NumGet(l, 0, "ptr") != 0x54494D50 || !this.listo)
            return
        SetTimer(() => this.Muestra(), -1), SetTimer(() => Actualiza.AlVolver(), -800)
        if (this.idioma = "" || !this.preguntado)           ; arrancó escondido con Windows: las preguntas de la primera vez, ahora
            SetTimer(() => this.Arranca(false), -400)
        return 1
    }
    static MEnergia(w, *) {                                 ; volvió de la suspensión: trae el tiempo de nuevo
        if (w = 7 || w = 18)
            SetTimer(() => this.Turno(true), -5000)
    }
    static Muestra(*) {
        if !DllCall("IsWindowVisible", "ptr", this.hwnd)
            this.Presenta(this.maxi)
        if DllCall("IsIconic", "ptr", this.hwnd)
            this.Estado(9)
        DllCall("SetForegroundWindow", "ptr", this.hwnd)
        if this.Viejo(10)
            this.Turno(true)
    }
    static Icono() {
        try {
            if A_IsCompiled {
                h1 := LoadPicture(A_ScriptFullPath, "Icon1 w32 h32", &t), h2 := LoadPicture(A_ScriptFullPath, "Icon1 w16 h16", &t)
                SendMessage(0x80, 1, h1, , this.hwnd), SendMessage(0x80, 0, h2, , this.hwnd)
            } else if FileExist(A_ScriptDir "\TiempoBX.ico")
                SendMessage(0x80, 1, LoadPicture(A_ScriptDir "\TiempoBX.ico", "w32 h32", &t), , this.hwnd)
        }
    }
    static Ent(v, d, a, b) => IsInteger(v) ? Max(a, Min(b, Integer(v))) : d

    ; ── Ajustes y datos ────────────────────────────────────────────────
    static props := Map("cada", 15, "sel", 1)
    static llaves := Map("avisos", 1, "bandeja", 1, "inicio", 1, "usarUbic", 1, "preguntado", 0, "fijada", 0, "animV", 1)
    static Lee() {
        f := this.dir "\config.ini", L := (k, d) => IniRead(f, "general", k, d)
        plv := IniRead(f, "general", "pesoLetra", 1), this.letraPeso := IsInteger(plv) ? Max(1, Min(3, Integer(plv))) : 1, Gfx.peso := this.letraPeso
        tlv := IniRead(f, "general", "tamLetra", 115), this.letraTam := IsInteger(tlv) ? Max(80, Min(140, Integer(tlv))) : 115, this.letraGruesa := IniRead(f, "general", "letraGruesa", 1) = 1
        Gfx.grueso := this.letraGruesa, Gfx.letraTam := this.letraTam / 100
        this.idioma := L("idioma", ""), Lengua.Pon(this.idioma = "" ? Lengua.Sistema() : this.idioma)
        Tema.motor := L("motor", "Automático"), Tema.motor := Tema.motor = "Windows" || Tema.motor = "Fondo de pantalla" ? Tema.motor : "Automático", Tema.material := L("material", "Acrílico"), Tema.modo := L("tema", "Sistema"), Tema.acento := L("acento", "Ámbar"), Tema.intens := L("intensidad", "Normal"), Tema.tono := L("tono", "") = "Grafito" ? "Grafito" : "Predeterminado"
        Tema.material := Tema.materiales[this.Ind(Tema.materiales, Tema.material, 3)]
        Tema.LeeVidrio(L)
        if (Tema.acento != "Sistema" && !Tema.colores.Has(Tema.acento))
            Tema.acento := "Sistema"
        Gfx.letra := L("letra", "Nítido"), this.escala := this.Ent(L("interfaz", 100), 100, 90, 125)
        for k, d in this.props
            this.%k% := this.Ent(L(k, d), d, 0, 9999)
        for k, d in this.llaves
            this.%k% := L(k, d) = 1
        this.cada := this.Ind([15, 30, 60, 120], this.cada, 0) ? this.cada : 15
        if (L("cadaV", "") = "")                            ; la 1.0.0 venía con 30 minutos: ahora 15, así el ícono sigue más de cerca la temperatura
            this.cada := this.cada = 30 ? 15 : this.cada, FileExist(this.dir "\config.ini") ? IniWrite(2, this.dir "\config.ini", "general", "cadaV") : 0
        if ((u := L("ultAviso", "")) != "")
            this.avisados[u] := 1
        this.uTemp := L("temperatura", "c") = "f" ? "f" : "c", this.uViento := this.Ind(["kmh", "ms", "mph", "kn"], v := L("viento", "kmh"), 0) ? v : "kmh", this.uLluvia := L("lluvia", "mm") = "in" ? "in" : "mm"
        this.anchoIni := this.Ent(L("ancho", ""), Round(1040 * A_ScreenDPI / 96), 560, 9999), this.altoIni := this.Ent(L("alto", ""), Round(720 * A_ScreenDPI / 96), 460, 9999), this.maxIni := L("maximizada", 0) = 1
    }
    static GuardaCfg() {
        f := this.dir "\config.ini", DirCreate(this.dir)
        if !FileExist(f)
            FileAppend("", f, "UTF-16")
        d := Map("motor", Tema.motor, "material", Tema.material, "tema", Tema.modo, "acento", Tema.acento, "intensidad", Tema.intens, "tono", Tema.tono, "letra", Gfx.letra, "interfaz", this.escala
            , "maximizada", this.maxi ? 1 : 0, "idioma", this.idioma, "temperatura", this.uTemp, "viento", this.uViento, "lluvia", this.uLluvia, "cadaV", 2)
        for k in this.props
            d[k] := this.%k%
        for k in this.llaves
            d[k] := this.%k% ? 1 : 0
        if (!this.maxi && !WinGetMinMax(this.hwnd) && DllCall("IsWindowVisible", "ptr", this.hwnd)) {
            WinGetPos(, , &w, &h, this.hwnd)
            d["ancho"] := w, d["alto"] := h
        }
        Tema.GuardaVidrio(d)
        d["letraGruesa"] := this.letraGruesa ? 1 : 0, d["tamLetra"] := this.letraTam, d["pesoLetra"] := this.letraPeso
        for k, v in d
            IniWrite(v, f, "general", k)
    }
    static Segura(ruta, t) {
        try {
            f := FileOpen(ruta ".tmp", "w", "UTF-8"), f.Write(t), f.Close(), FileMove(ruta ".tmp", ruta, 1)
        }
    }
    static LeeDatos() {                                     ; las ciudades guardadas
        try loop parse FileRead(this.dir "\ciudades.txt", "UTF-8"), "`n", "`r" {
            q := StrSplit(A_LoopField, "`t")
            if (q.Length >= 5 && IsNumber(q[4]) && IsNumber(q[5]))
                this.ciudades.Push({nom: q[1], region: q[2], pais: q[3], lat: Number(q[4]), lon: Number(q[5]), auto: q.Length >= 6 && q[6] = 1})
        }
        this.sel := Max(1, Min(this.sel, this.ciudades.Length))
        try {                                               ; lo último que se trajo, para mostrar algo enseguida
            for c in this.ciudades
                if FileExist(f := this.dir "\cache\" this.Clave(c) ".json")
                    this.Guarda1(c, Json.Lee(FileRead(f, "UTF-8")), FileGetTime(f, "M"), false)
        }
    }
    static GuardaCiudades() {
        s := ""
        for c in this.ciudades
            s .= c.nom "`t" c.region "`t" c.pais "`t" Format("{:.4f}`t{:.4f}", c.lat, c.lon) "`t" (c.auto ? 1 : 0) "`n"
        this.Segura(this.dir "\ciudades.txt", s)
    }
    static Cubre(si) {
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 13, "int*", si ? 1 : 0, "uint", 4)
    }
    static Sale(motivo, *) {
        if !this.listo
            return
        this.Cubre(true)
        DllCall("CreateTimerQueueTimer", "ptr*", &x := 0, "ptr", 0, "ptr", DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandleW", "wstr", "kernel32", "ptr"), "astr", "TerminateProcess", "ptr"), "ptr", -1, "uint", 8000, "uint", 0, "uint", 8)
        try this.GuardaCfg()
        try this.GuardaCiudades()
        this.Cubre(true), DllCall("ShowWindow", "ptr", this.hwnd, "int", 0)
        DllCall("TerminateProcess", "ptr", -1, "uint", 0)
    }
    static Cierra(*) {                                      ; la X: queda junto a la hora para avisar, o se cierra del todo
        if this.dlg
            return this.Refresca()
        if this.bandeja {
            this.GuardaCfg(), this.pop := 0, this.Cubre(true), DllCall("ShowWindow", "ptr", this.hwnd, "int", 0)   ; tapada: así no queda el vidrio de la ventana a la vista
            if !this.avisadoBandeja
                this.avisadoBandeja := true, TrayTip(Tr("Sigue junto a la hora para avisarte si va a llover. Para cerrarlo del todo, usá «Salir» en este ícono."), Tr(this.nombre), 0x10)
            return
        }
        ExitApp()
    }
    static avisadoBandeja := false
    static PonInicio() {                                    ; arrancar con Windows, escondido, para los avisos
        k := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run", v := '"' A_ScriptFullPath '" /fondo'
        if !A_IsCompiled
            v := '"' A_AhkPath '" "' A_ScriptFullPath '" /fondo'
        try RegDelete(k, "TiempoModerno")                   ; el nombre de antes
        try (this.inicio && this.bandeja) ? RegWrite(v, "REG_SZ", k, "TiempoBX") : RegDelete(k, "TiempoBX")
    }

    ; ── El ícono junto a la hora: la temperatura ───────────────────────
    static PonBandeja() {
        A_TrayMenu.Delete()
        A_TrayMenu.Add(Tr("Abrir Tiempo"), (*) => this.Muestra()), A_TrayMenu.Add(Tr("Actualizar"), (*) => this.Turno(true)), A_TrayMenu.Add()
        A_TrayMenu.Add(Tr("Salir"), (*) => ExitApp()), A_TrayMenu.Default := Tr("Abrir Tiempo"), A_TrayMenu.ClickCount := 1
        A_IconHidden := !this.bandeja, this.PonIconoT()
    }
    static iconoT := 0
    static PonIconoT() {                                    ; dibuja la temperatura en el ícono (como el de la batería)
        c := this.Ciudad(), d := c ? this.datos.Get(this.Clave(c), 0) : 0
        if (!this.bandeja)
            return
        if !d {
            try TraySetIcon(A_IsCompiled ? A_ScriptFullPath : A_ScriptDir "\TiempoBX.ico")
            A_IconTip := Tr(this.nombre)
            return
        }
        t := Round(this.Temp(d.cur.temp)), n := 32 * (A_ScreenDPI // 96 >= 2 ? 2 : 1), oscuro := !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "SystemUsesLightTheme", 0)
        bm := 0, g := 0, DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", n, "int", n, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bm)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bm, "ptr*", &g), DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", 4), DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4)
        s := t "°", fam := 0, DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI", "ptr", 0, "ptr*", &fam)
        fo := 0, DllCall("gdiplus\GdipCreateFont", "ptr", fam, "float", n * (StrLen(s) > 3 ? 0.5 : StrLen(s) > 2 ? 0.62 : 0.72), "int", 1, "int", 2, "ptr*", &fo)
        sf := 0, DllCall("gdiplus\GdipCreateStringFormat", "int", 0x1000, "int", 0, "ptr*", &sf), DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", sf, "int", 1), DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", sf, "int", 1)
        br := 0, DllCall("gdiplus\GdipCreateSolidFill", "uint", oscuro ? 0xFFFFFFFF : 0xFF1A1A1A, "ptr*", &br), rf := Buffer(16), NumPut("float", -4, "float", 0, "float", n + 8, "float", n, rf)
        DllCall("gdiplus\GdipDrawString", "ptr", g, "wstr", s, "int", -1, "ptr", fo, "ptr", rf, "ptr", sf, "ptr", br)
        hi := 0, DllCall("gdiplus\GdipCreateHICONFromBitmap", "ptr", bm, "ptr*", &hi)
        for v in [[br, "GdipDeleteBrush"], [sf, "GdipDeleteStringFormat"], [fo, "GdipDeleteFont"], [fam, "GdipDeleteFontFamily"], [g, "GdipDeleteGraphics"], [bm, "GdipDisposeImage"]]
            DllCall("gdiplus\" v[2], "ptr", v[1])
        if hi {
            try TraySetIcon("HICON:" hi)
            if this.iconoT
                DllCall("DestroyIcon", "ptr", this.iconoT)
            this.iconoT := hi
        }
        A_IconTip := c.nom ": " t "° · " Tr(Cielo.Nombre(d.cur.cod))
    }

    ; ── Unidades ───────────────────────────────────────────────────────
    static Temp(c) => this.uTemp = "f" ? c * 9 / 5 + 32 : c
    static TempT(c) => c = "" ? "–" : Round(this.Temp(c)) "°"
    static VientoT(k) => k = "" ? "–" : this.uViento = "ms" ? Round(k / 3.6, 1) " m/s" : this.uViento = "mph" ? Round(k / 1.609) " mph" : this.uViento = "kn" ? Round(k / 1.852) " kn" : Round(k) " km/h"
    static VientoN(k) => this.uViento = "ms" ? k / 3.6 : this.uViento = "mph" ? k / 1.609 : this.uViento = "kn" ? k / 1.852 : k
    static VientoU() => this.uViento = "ms" ? "m/s" : this.uViento = "mph" ? "mph" : this.uViento = "kn" ? "kn" : "km/h"
    static LluviaT(mm) => this.Coma(this.uLluvia = "in" ? Round(mm / 25.4, 2) " in" : Round(mm, 1) " mm")
    static Coma(t) => Lengua.lang = "en" ? t : StrReplace(t, ".", ",")
    static Rumbo(g) {                                       ; de dónde viene el viento
        static r := ["N", "NE", "E", "SE", "S", "SO", "O", "NO"], re := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        return (Lengua.lang = "en" ? re : r)[Mod(Round(g / 45), 8) + 1]
    }

    ; ── Traer el tiempo ────────────────────────────────────────────────
    static Clave(c) => Format("{:.2f},{:.2f}", c.lat, c.lon)
    static Ciudad() => this.ciudades.Length ? this.ciudades[Max(1, Min(this.sel, this.ciudades.Length))] : 0
    static Viejo(min, c := 0) {
        c := c ? c : this.Ciudad()
        if !c
            return false
        d := this.datos.Get(this.Clave(c), 0)
        return !d || DateDiff(A_Now, d.cuando, "Minutes") >= min
    }
    static Turno(ya := false) {                             ; cada minuto: ¿toca traer el tiempo de alguna ciudad?
        for c in this.ciudades                              ; sin conexión, reintenta cada 5 minutos, no cada minuto
            if (ya && A_Index = this.sel && A_TickCount - this.intento.Get(this.Clave(c), -999999) > 15000 || this.Viejo(this.cada, c) && A_TickCount - this.intento.Get(this.Clave(c), -999999) > 300000)
                this.Trae(c)
    }
    static Trae(c) {
        k := this.Clave(c)
        if this.pidiendo.Has(k)
            return
        p := {k: k, aire: "", hecho: false}, this.pidiendo[k] := p, this.intento[k] := A_TickCount, this.Refresca()
        u := "https://api.open-meteo.com/v1/forecast?latitude=" Format("{:.4f}", c.lat) "&longitude=" Format("{:.4f}", c.lon) "&timezone=auto&forecast_days=16"
            . "&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m"
            . "&hourly=temperature_2m,precipitation_probability,precipitation,weather_code,is_day,uv_index,visibility,apparent_temperature,relative_humidity_2m,wind_speed_10m,wind_direction_10m,wind_gusts_10m,pressure_msl&minutely_15=precipitation&forecast_minutely_15=96"
            . "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,sunrise,sunset,uv_index_max,wind_speed_10m_max,wind_gusts_10m_max,wind_direction_10m_dominant,sunshine_duration,daylight_duration,precipitation_hours,apparent_temperature_max,apparent_temperature_min"
        Red.Pide(u, ObjBindMethod(this, "LlegaF", c, p))
        a := "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=" Format("{:.4f}", c.lat) "&longitude=" Format("{:.4f}", c.lon) "&timezone=auto&forecast_days=4"
            . "&current=european_aqi,us_aqi,pm2_5,pm10,ozone,nitrogen_dioxide,sulphur_dioxide,carbon_monoxide,alder_pollen,birch_pollen,grass_pollen,mugwort_pollen,olive_pollen,ragweed_pollen"
            . "&hourly=european_aqi,alder_pollen,birch_pollen,grass_pollen,mugwort_pollen,olive_pollen,ragweed_pollen"
        Red.Pide(a, ObjBindMethod(this, "LlegaA", c, p))
    }
    static Motivo(st, tx) {                                 ; lo que dijo Open-Meteo, para mostrarlo
        try {
            j := Json.Lee(tx)
            if (j is Map && j.Has("reason"))
                return j["reason"]
        }
        for q in [["80072EE7", "no se encontró el servidor. ¿Hay internet?"], ["80072EFD", "no se pudo conectar"], ["80072EFE", "se cortó la conexión"], ["80072EE2", "tardó demasiado"], ["timeout", "tardó demasiado"], ["80072F8F", "falló la conexión segura. ¿La fecha y hora de Windows están bien?"]]
            if InStr(tx, q[1])
                return Tr(q[2])
        return st ? Tr("código") " " st : Trim(StrReplace(tx, "`r`n", " "))
    }
    static LlegaF(c, p, st, tx) {                           ; el pronóstico: se muestra apenas llega, sin esperar el aire
        if (this.pidiendo.Get(p.k, 0) = p)
            this.pidiendo.Delete(p.k)
        if (st != 200) {
            m := this.Motivo(st, tx), (this.sinRed = "" ? this.Anota("Open-Meteo (pronóstico) no respondió bien: " st " · " SubStr(tx, 1, 200)) : 0)
            this.sinRed := Tr(st ? "Open-Meteo respondió con un error: " : "Sin conexión con Open-Meteo: ") m
            return this.Refresca()
        }
        try {
            j := Json.Lee(tx), p.j := j
            if (p.aire is Map)
                j["aire"] := p.aire
            this.GuardaCache(p.k, j), this.Guarda1(c, j, A_Now, true), this.sinRed := "", p.hecho := true
        } catch as e
            this.Anota("No se pudo leer el pronóstico: " e.Message " L" e.Line " · " SubStr(tx, 1, 120)), this.sinRed := Tr("Open-Meteo respondió algo que no se pudo leer")
        this.Refresca()
    }
    static LlegaA(c, p, st, tx) {                           ; la calidad del aire: si llega después, se suma
        if (st != 200)
            return this.sinRed != "" ? 0 : this.Anota("Open-Meteo (aire) no respondió bien: " st " · " SubStr(this.Motivo(st, tx), 1, 200))
        try {
            p.aire := Json.Lee(tx)
            if p.hecho
                p.j["aire"] := p.aire, this.GuardaCache(p.k, p.j), this.Guarda1(c, p.j, A_Now, false), this.Refresca()
        } catch as e
            this.Anota("No se pudo leer la calidad del aire: " e.Message " L" e.Line)
    }
    static GuardaCache(k, j) {
        try {
            DirCreate(this.dir "\cache"), f := FileOpen(this.dir "\cache\" k ".json", "w", "UTF-8"), f.Write(this.AJson(j)), f.Close()
        }
    }
    static AJson(v) {                                       ; para la copia guardada
        if v is Map {
            s := ""
            for k, x in v
                s .= (s = "" ? "" : ",") '"' k '":' this.AJson(x)
            return "{" s "}"
        }
        if v is Array {
            s := ""
            for x in v
                s .= (A_Index = 1 ? "" : ",") this.AJson(x)
            return "[" s "]"
        }
        if (v is Number)
            return v ""
        return '"' StrReplace(StrReplace(StrReplace(v, "\", "\\"), '"', '\"'), "`n", "\n") '"'
    }
    static Guarda1(c, j, cuando, nuevo) {                   ; arma lo que se muestra con la respuesta de Open-Meteo
        cu := j["current"], h := j["hourly"], dd := j["daily"], G := (m, k, i) => m.Has(k) && m[k] is Array && i <= m[k].Length ? m[k][i] : ""
        d := {cuando: cuando, off: j.Get("utc_offset_seconds", 0), tz: j.Get("timezone", "")}
        d.cur := {temp: cu["temperature_2m"], sens: cu["apparent_temperature"], hum: cu["relative_humidity_2m"], cod: cu["weather_code"], dia: cu["is_day"]
            , viento: cu["wind_speed_10m"], rumbo: cu["wind_direction_10m"], rafaga: cu.Get("wind_gusts_10m", ""), presion: cu["pressure_msl"], nubes: cu["cloud_cover"], lluvia: cu["precipitation"], hora: cu["time"]}
        d.horas := []
        for i, t in h["time"]
            d.horas.Push({t: t, temp: G(h, "temperature_2m", i), prob: G(h, "precipitation_probability", i), mm: G(h, "precipitation", i), cod: G(h, "weather_code", i), dia: G(h, "is_day", i), uv: G(h, "uv_index", i), vis: G(h, "visibility", i)
                , sens: G(h, "apparent_temperature", i), hum: G(h, "relative_humidity_2m", i), viento: G(h, "wind_speed_10m", i), rumbo: G(h, "wind_direction_10m", i), rafaga: G(h, "wind_gusts_10m", i), presion: G(h, "pressure_msl", i)})
        d.cuartos := []
        if j.Has("minutely_15")
            for i, t in j["minutely_15"]["time"]
                d.cuartos.Push({t: t, mm: G(j["minutely_15"], "precipitation", i)})
        d.dias := []
        for i, t in dd["time"]
            if (G(dd, "temperature_2m_max", i) != "" && G(dd, "temperature_2m_min", i) != "")     ; los últimos días a veces llegan vacíos
            d.dias.Push({t: t, cod: G(dd, "weather_code", i), max: G(dd, "temperature_2m_max", i), min: G(dd, "temperature_2m_min", i), prob: G(dd, "precipitation_probability_max", i)
                , mm: G(dd, "precipitation_sum", i), sale: G(dd, "sunrise", i), pone: G(dd, "sunset", i), uv: G(dd, "uv_index_max", i), viento: G(dd, "wind_speed_10m_max", i)
                , rafaga: G(dd, "wind_gusts_10m_max", i), rumbo: G(dd, "wind_direction_10m_dominant", i), sol: G(dd, "sunshine_duration", i), luz: G(dd, "daylight_duration", i), hlluvia: G(dd, "precipitation_hours", i), smax: G(dd, "apparent_temperature_max", i), smin: G(dd, "apparent_temperature_min", i)})
        d.aire := 0
        if (j.Has("aire") && j["aire"].Has("current")) {
            a := j["aire"]["current"], d.aire := {eu: a.Get("european_aqi", ""), us: a.Get("us_aqi", ""), pm25: a.Get("pm2_5", ""), pm10: a.Get("pm10", ""), o3: a.Get("ozone", ""), no2: a.Get("nitrogen_dioxide", "")
                , so2: a.Get("sulphur_dioxide", ""), co: a.Get("carbon_monoxide", ""), polen: Map(), horas: [], polenH: Map()}
            for p in ["alder", "birch", "grass", "mugwort", "olive", "ragweed"]
                if (a.Get(p "_pollen", "") != "")
                    d.aire.polen[p] := a[p "_pollen"]
            if (j["aire"].Has("hourly"))
                for i, t in j["aire"]["hourly"]["time"]
                    d.aire.horas.Push({t: t, eu: G(j["aire"]["hourly"], "european_aqi", i)})
            if (j["aire"].Has("hourly"))                     ; el polen de los próximos días (Open-Meteo solo lo tiene para Europa)
                for p in ["alder", "birch", "grass", "mugwort", "olive", "ragweed"] {
                    L := []
                    for i, t in j["aire"]["hourly"]["time"]
                        if ((v := G(j["aire"]["hourly"], p "_pollen", i)) != "")
                            L.Push({t: t, v: v})
                    if L.Length
                        d.aire.polenH[p] := L
                }
        }
        this.datos[this.Clave(c)] := d
        if (c = this.Ciudad())
            this.PonIconoT()
        if (nuevo && this.ciudades.Length && this.ciudades[1] = c)
            this.MiraAvisos(c, d)
    }
    static Ahi(d) => FormatTime(DateAdd(A_NowUTC, d.off, "Seconds"), "yyyy-MM-dd'T'HH:mm")     ; la hora en esa ciudad
    static Desde(d) {                                       ; índice de la hora actual en la lista por hora
        a := SubStr(this.Ahi(d), 1, 13) ":00"
        for i, h in d.horas
            if (StrCompare(h.t, a) >= 0)
                return i
        return 1
    }

    ; ── Avisos ─────────────────────────────────────────────────────────
    static MiraAvisos(c, d) {                               ; solo la primera ciudad de la lista
        if (!this.avisos || !d.horas.Length)
            return
        hoy := SubStr(this.Ahi(d), 1, 10), ahora := this.Ahi(d), i0 := this.Desde(d)
        loop Min(12, d.horas.Length - i0 + 1) {
            h := d.horas[i0 + A_Index - 1]
            if (h.prob != "" && h.prob >= 50 || h.mm != "" && h.mm >= 0.3 || Cielo.Llueve(h.cod) && h.prob != "" && h.prob >= 35) {
                t := h.t
                for q in d.cuartos                          ; con el detalle cada 15 minutos, la hora exacta
                    if (SubStr(q.t, 1, 13) = SubStr(h.t, 1, 13) && q.mm != "" && q.mm >= 0.1) {
                        t := q.t
                        break
                    }
                if (StrCompare(t, ahora) < 0)
                    t := ahora
                clave := c.nom "|" SubStr(t, 1, 13)
                if this.avisados.Has(clave) || A_Index = 1 && Cielo.Llueve(d.cur.cod) && d.cur.lluvia > 0
                    return                                  ; ya avisado, o ya está lloviendo
                for k in this.avisados                      ; uno por tanda de lluvia: no avisa de nuevo la hora siguiente
                    if (InStr(k, c.nom "|" SubStr(t, 1, 10)) = 1 && Abs(Integer(SubStr(k, -2)) - Integer(SubStr(t, 12, 2))) <= 2)
                        return
                this.avisados[clave] := 1
                try IniWrite(clave, this.dir "\config.ini", "general", "ultAviso")     ; para no repetirlo si se reinicia la PC
                dia := SubStr(t, 1, 10) = hoy ? Tr("hoy") : Tr("mañana")
                tit := h.cod >= 95 ? Format(Tr("Se esperan tormentas {} a las {}"), dia, SubStr(t, 12, 5)) : Format(Tr("Va a llover {} a las {}"), dia, SubStr(t, 12, 5))
                TrayTip(tit "`n" c.nom " · " (h.prob != "" ? Format(Tr("{} % de probabilidad"), h.prob) : ""), Tr(this.nombre), 0x10)
                return
            }
        }
    }

    ; ── Buscar ciudades ────────────────────────────────────────────────
    static BuscaC() {                                       ; mientras escribe: espera un poco y pregunta
        SetTimer(this.fBusca, -450)
    }
    static BuscaYa() {
        q := Trim(this.eds["ciudad"].t)
        if (StrLen(q) < 2)
            return (this.busq := [], this.Refresca())
        this.buscando := true, this.Refresca(), pedido := q
        n := InStr(q, ",") ? Trim(SubStr(q, 1, InStr(q, ",") - 1)) : q             ; «Córdoba, Argentina»: busca Córdoba y filtra por el resto
        Red.Pide("https://geocoding-api.open-meteo.com/v1/search?count=" (n != q ? 50 : 20) "&format=json&language=" Lengua.lang "&name=" Red.Cod(n), (st, tx) => this.LlegaBusq(pedido, st, tx))
    }
    static LlegaBusq(pedido, st, tx) {
        if (pedido != Trim(this.eds["ciudad"].t))
            return
        this.buscando := false, this.busq := [], vistos := Map(), filtro := InStr(pedido, ",") ? this.SinTilde(Trim(SubStr(pedido, InStr(pedido, ",") + 1))) : ""
        try {
            j := Json.Lee(tx)
            if (st = 200 && j.Has("results"))
                for r in j["results"] {                     ; hay pueblos con el mismo nombre: se muestra el municipio, y los repetidos se saltean
                    c := {nom: r["name"], region: r.Get("admin1", ""), pais: r.Get("country", ""), lat: r["latitude"], lon: r["longitude"], auto: false, zona: r.Get("admin2", "")}
                    k := c.nom "|" c.zona "|" c.region "|" c.pais, fc := r.Get("feature_code", "")
                    if (SubStr(fc, 1, 3) = "PCL" || filtro != "" && !InStr(this.SinTilde(c.zona " " c.region " " c.pais), filtro))
                        continue                            ; un país entero no es un lugar para el pronóstico
                    if (!vistos.Has(k) && this.busq.Length < 8)
                        vistos[k] := 1, this.busq.Push(c)
                }
        }
        if (st != 200)
            this.Aviso("No se pudo buscar: revisá la conexión")
        this.Refresca()
    }
    static SinTilde(t) {
        for q in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"], ["ã", "a"], ["õ", "o"], ["â", "a"], ["ê", "e"], ["ô", "o"], ["ç", "c"]]
            t := StrReplace(t, q[1], q[2])
        return StrLower(t)
    }
    static Agrega(c) {
        for x in this.ciudades
            if (this.Clave(x) = this.Clave(c))
                return (this.sel := A_Index, this.sec := "hoy", this.Refresca())
        this.ciudades.Push(c), this.sel := this.ciudades.Length, this.GuardaCiudades(), this.GuardaCfg()
        this.eds["ciudad"].Pon(""), this.busq := [], this.foco := "", this.sec := "hoy", this.Trae(c), this.Refresca()
    }
    static Quita(i) {
        if (i < 1 || i > this.ciudades.Length)
            return
        c := this.ciudades.RemoveAt(i), this.datos.Delete(this.Clave(c))
        try FileDelete(this.dir "\cache\" this.Clave(c) ".json")
        this.sel := Max(1, Min(this.sel, this.ciudades.Length)), this.GuardaCiudades(), this.PonIconoT(), this.Refresca()
    }
    static Primera(i) {                                     ; la primera es la del ícono y los avisos
        c := this.ciudades.RemoveAt(i), this.ciudades.InsertAt(1, c), this.sel := 1, this.GuardaCiudades(), this.PonIconoT(), this.Refresca()
        this.Aviso("Es la ciudad principal: la del ícono y los avisos")
    }
    static Ubicame(callado := false, *) {                   ; con la ubicación de Windows
        if !callado
            this.Aviso("Buscando tu ubicación…")
        Geo.Pide((la, lo) => this.Ubicado(la, lo, callado))
    }
    static Ubicado(la, lo, callado) {
        if (la = "") {
            if !callado
                this.Mensaje("No se pudo saber dónde estás", lo = "apagada" || lo = "no" ? "Prendé la ubicación en Configuración de Windows > Privacidad y seguridad > Ubicación, también «Permitir que las aplicaciones de escritorio accedan a la ubicación». O buscá tu ciudad por el nombre." : "Windows tardó demasiado en responder. Probá de nuevo o buscá tu ciudad por el nombre.")
            return
        }
        la := Number(Format("{:.2f}", la)), lo := Number(Format("{:.2f}", lo))             ; con dos decimales alcanza (un kilómetro): no se manda la posición exacta
        c := {nom: Tr("Mi ubicación"), region: "", pais: "", lat: la, lon: lo, auto: true}
        for x in this.ciudades                              ; reemplaza la anterior «Mi ubicación»
            if x.auto {
                x.lat := la, x.lon := lo, c := x
                break
            }
        if (this.Ind(this.ciudades, c, 0) = 0)
            this.ciudades.InsertAt(1, c), this.sel := 1
        this.GuardaCiudades(), this.sec := "hoy", this.Trae(c), this.Refresca()
        Red.Pide("https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=10&accept-language=" Lengua.lang "&lat=" Format("{:.2f}", la) "&lon=" Format("{:.2f}", lo), (st, tx) => this.Nombra(c, st, tx))
    }
    static Nombra(c, st, tx) {                              ; el nombre del lugar (OpenStreetMap)
        try {
            j := Json.Lee(tx), a := j["address"]
            for k in ["city", "town", "village", "municipality", "county", "state"]
                if a.Has(k) {
                    c.nom := a[k], c.region := a.Get("state", ""), c.pais := a.Get("country", "")
                    break
                }
            this.GuardaCiudades(), this.PonIconoT(), this.Refresca()
        }
    }
    static Filtra() {
    }
    static Mira() {                                         ; al volver a la ventana: si pasó un rato, trae de nuevo
        if this.Viejo(this.cada)
            this.Turno(true)
    }

    static Pregunta(tit, txt, bot, campo := "", campos := 0) {
        this.vista := "edit"
        this.pop := 0, this.dlg := {tit: tit, txt: txt, bot: bot, campo: campo, campos: campos ? campos : campo = "" ? [] : [[campo, ""]], cur: 1}, this.foco := campo, this.parpadeo := true, this.Refresca()
    }
    static Mensaje(tit, txt) => this.Pregunta(tit, txt, [["Aceptar", 0]])
    static Responde(i, *) {
        if !this.dlg
            return
        f := this.dlg.bot[i][2], this.dlg := 0, this.foco := ""
        if f
            f.Call()
        this.Refresca()
    }
    static Parte(t, w, tam) {                               ; corta un texto en renglones que entren en el ancho
        L := []
        loop parse t, "`n" {
            r := ""
            for p in StrSplit(A_LoopField, " ") {
                n := r (r = "" ? "" : " ") p
                if (Gfx.MideC(n, tam) <= w) {
                    r := n
                    continue
                }
                if (r != "")
                    L.Push(r)
                while (Gfx.MideC(p, tam) > w) {              ; rutas largas sin espacios
                    k := StrLen(p)
                    while (k > 1 && Gfx.MideC(SubStr(p, 1, k), tam) > w)
                        k--
                    L.Push(SubStr(p, 1, k)), p := SubStr(p, k + 1)
                }
                r := p
            }
            L.Push(r)
        }
        return L
    }
    static Mia(h) => h = this.hwnd
    ; El dibujo en memoria no necesita un DC de pantalla. Al abrir se prepara
    ; antes de hacer visible la ventana. WM_PAINT también usa esta misma rutina.
    static Renderiza(pw, ph) {
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            Gfx.Lienzo(pw, ph), this.escUsada := Gfx.esc, this.sucio := "todo"
        z := this.sucio, this.sucio := "", k := Gfx.esc
        if (z != "") {
            ah := A_TickCount, this.dt := Min(40, ah - this.tPrev), this.tPrev := ah, this.animando := this.sigue := false
            if z is Array {
                for q in z
                    this.Pinta(pw / k, ph / k, [q[1], q[2], q[3] - q[1], q[4] - q[2]])
            } else
                this.Pinta(pw / k, ph / k)
            for id, v in this.anim
                if (this.sobre == id ? v < 1 : true)
                    this.animando := true
            if this.sigue
                SetTimer(this.fCuadro, -10)
            else if this.animando
                SetTimer(this.fAnima, -10)
        }
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("GdiFlush")
    }
    static MPinta(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h)) {
            ; Conserva la última imagen real aunque Windows informe un tamaño de ícono.
            DllCall("ValidateRect", "ptr", h, "ptr", 0)
            return 0
        }
        if this.pintando {
            DllCall("ValidateRect", "ptr", h, "ptr", 0), this.repinta := true
            return 0
        }
        this.Medida(&pw, &ph)
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            this.sucio := "todo"
        if (this.sucio = "todo")
            DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0)
        this.pintando := true, this.repinta := false
        ps := Buffer(80, 0), dc := DllCall("BeginPaint", "ptr", h, "ptr", ps, "ptr")
        try {
            i := A_PtrSize + 4                              ; PAINTSTRUCT.rcPaint
            x := NumGet(ps, i, "int"), y := NumGet(ps, i + 4, "int")
            an := NumGet(ps, i + 8, "int") - x, al := NumGet(ps, i + 12, "int") - y
            if (dc && pw > 0 && ph > 0 && (an <= 0 || al <= 0))
                this.Renderiza(pw, ph)
            else if (dc && pw > 0 && ph > 0) {
                this.Renderiza(pw, ph)
                ; Una transición rápida puede interrumpir hasta un hilo crítico.
                this.Medida(&actualW, &actualH)
                if (actualW != pw || actualH != ph || this.escUsada != Gfx.esc)
                    this.repinta := true
                else if !this.minimizada {
                    de := Tema.falso ? Papel.Junta(x, y, an, al) : Gfx.hdc
                    DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", an, "int", al, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
                    DllCall("GdiFlush")
                }
            }
        } finally {
            DllCall("EndPaint", "ptr", h, "ptr", ps)
            this.pintando := false
        }
        if (!this.minimizada && (this.repinta || this.sucio != ""))
            this.Refresca()
        return 0
    }
    static Medida(&w, &h) {
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", this.hwnd, "ptr", r)
        w := NumGet(r, 8, "int"), h := NumGet(r, 12, "int")
    }
    static Refresca() {
        if this.listo
            Rueda.Vence(), this.sucio := "todo", DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", 0, "int", 0)
    }
    static RefrescaIds(ids*) {                              ; redibuja solo los elementos indicados
        if (this.sucio = "todo")
            return
        z := this.sucio is Array ? this.sucio : [], k := Gfx.esc
        for id in ids {
            if !this.rects.Has(id)
                continue
            r := this.rects[id], n := [r[1] - 3, r[2] - 3, r[1] + r[3] + 3, r[2] + r[4] + 3], i := z.Length
            b := Buffer(16), NumPut("int", Floor(n[1] * k), "int", Floor(n[2] * k), "int", Ceil(n[3] * k), "int", Ceil(n[4] * k), b)
            DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", b, "int", 0)
            while i > 0 {                                   ; junta las zonas que se tocan; las lejanas van por separado
                q := z[i], u := [Min(n[1], q[1]), Min(n[2], q[2]), Max(n[3], q[3]), Max(n[4], q[4])]
                if (z.Length > 4 || (u[3] - u[1]) * (u[4] - u[2]) <= 1.25 * ((n[3] - n[1]) * (n[4] - n[2]) + (q[3] - q[1]) * (q[4] - q[2])))
                    n := u, z.RemoveAt(i), i := z.Length
                else
                    i--
            }
            z.Push(n)
        }
        if z.Length
            this.sucio := z
    }
    static Anima() => this.RefrescaIds(this.sobre, this.anim*)
    static MCalcula(w, l, m, h) {
        if !this.Mia(h)
            return
        ; En ambos formatos de WM_NCCALCSIZE el primer campo es el RECT propuesto.
        ; Windows puede dejar el marco invisible por fuera del monitor. Solo
        ; recortamos el cliente, sin mover la ventana al terminar la animación.
        if (l && DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h)) {
            mon := DllCall("MonitorFromRect", "ptr", l, "uint", 2, "ptr")
            mi := Buffer(40, 0), NumPut("uint", 40, mi)
            if (mon && DllCall("GetMonitorInfoW", "ptr", mon, "ptr", mi)) {
                iz := NumGet(mi, 20, "int"), ar := NumGet(mi, 24, "int")
                de := NumGet(mi, 28, "int"), ab := NumGet(mi, 32, "int")
                if (iz = NumGet(mi, 4, "int") && ar = NumGet(mi, 8, "int") && de = NumGet(mi, 12, "int") && ab = NumGet(mi, 16, "int"))
                    ab -= 1                                 ; deja acceso a la barra oculta
                iz := Max(iz, NumGet(l, 0, "int")), ar := Max(ar, NumGet(l, 4, "int"))
                de := Min(de, NumGet(l, 8, "int")), ab := Min(ab, NumGet(l, 12, "int"))
                if (de > iz && ab > ar)
                    NumPut("int", iz, "int", ar, "int", de, "int", ab, l)
            }
        }
        return 0
    }
    static XY(l) => [(l << 48 >> 48) / Gfx.esc, (l << 32 >> 48) / Gfx.esc]
    static XYp(l) {
        b := Buffer(8), NumPut("int", l << 48 >> 48, "int", l << 32 >> 48, b)
        DllCall("ScreenToClient", "ptr", this.hwnd, "ptr", b)
        return [NumGet(b, 0, "int") / Gfx.esc, NumGet(b, 4, "int") / Gfx.esc]
    }
    static MZona(w, l, m, h) {
        if !this.Mia(h)
            return
        if this.pc
            return 1
        p := this.XYp(l), this.Medida(&pw, &ph), W1 := pw / Gfx.esc, H1 := ph / Gfx.esc
        if !DllCall("IsZoomed", "ptr", h) {
            b := 6, z := (p[2] < b ? 3 : p[2] >= H1 - b ? 6 : 0) + (p[1] < b ? 1 : p[1] >= W1 - b ? 2 : 0)
            if z
                return [10, 11, 12, 13, 14, 15, 16, 17][z]
        }
        q := this.Busca(p[1], p[2])
        if (q && q.id = "w.max")
            return 9                                        ; muestra los diseños de acople de Windows 11
        return p[2] < 42 && !q ? 2 : 1
    }
    static MActivaNC(w, l, m, h) {                          ; el material no se apaga al perder el foco
        if !this.Mia(h)
            return
        ; Al recuperar el foco, Windows aprovecha este aviso para dibujar su barra de título
        ; clásica encima. Se responde con la ventana "oculta" para él, así no dibuja nada.
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MSinMarco(w, l, m, h) {
        if this.Mia(h)
            return 0
    }
    static MLimites(w, l, m, h) {                           ; tamaño mínimo, y maximizada sin tapar la barra de tareas
        if !this.Mia(h)
            return
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        q := []
        loop 8
            q.Push(NumGet(mi, A_Index * 4, "int"))          ; 1-4: monitor completo · 5-8: área de trabajo
        bt := q[8] - q[6] = q[4] - q[2] && q[7] - q[5] = q[3] - q[1]      ; barra de tareas oculta: deja 1 px para poder llamarla
        NumPut("int", q[7] - q[5], "int", q[8] - q[6] - bt, "int", q[5] - q[1], "int", q[6] - q[2], l, 8)
        NumPut("int", Min(q[7] - q[5], Round(620 * Gfx.esc)), "int", Min(q[8] - q[6], Round(480 * Gfx.esc)), l, 24)
        return 0
    }
    static MUbica(w, l, m, h) {
        if (this.Mia(h) && this.minimizada && !this.tapaVuelta && !this.abriendo
            && !(NumGet(l, 2 * A_PtrSize + 16, "uint") & 1) && NumGet(l, 2 * A_PtrSize, "int") > -30000)
            this.TaparVuelta()                               ; vuelve de minimizada: tapada hasta tener su imagen
        if (!this.Mia(h) || !Tema.falso || !Gfx.g || this.abriendo || this.minimizada)
            return
        i := 2 * A_PtrSize                                  ; WINDOWPOS.x
        if !(NumGet(l, i + 16, "uint") & 2)
            this.Adelanta(NumGet(l, i, "int"), NumGet(l, i + 4, "int"))
    }
    static MActiva(w, l, m, h) {
        if !this.Mia(h)
            return
        this.activa := (w & 0xFFFF) != 0
        if !this.activa
            this.pop := 0
        else
            SetTimer(() => this.TomaFoco(), -1)
        this.Refresca()
        if (this.activa && this.listo)
            SetTimer(this.fMira, 2500), SetTimer(() => this.Mira(), -200)
    }
    static MTam(w, l, m, h) {
        if !this.Mia(h)
            return
        if (w = 1) {                                        ; SIZE_MINIMIZED
            this.minimizada := true, this.copiaCompleta := false
            if (this.Vela() && Gfx.g && !this.pintando) {   ; la imagen de vuelta ya sale con el fondo liso
                this.pintando := true
                try
                    this.Renderiza(Gfx.w, Gfx.h)
                finally
                    this.pintando := false
            }
            return
        }
        if (w != 0 && w != 2)
            return
        transicion := this.minimizada || (this.maxi != (w = 2))
        if (transicion && !this.minimizada && !this.abriendo)       ; maximizó o volvió con Win+flecha o arrastrando
            this.Vela()
        this.minimizada := false, this.maxi := w = 2, this.pop := 0
        this.Refresca()
        if (transicion && !this.abriendo && !this.pintando && DllCall("IsWindowVisible", "ptr", h))
            this.PresentaYa()
        if this.tapaVuelta
            this.TerminaVuelta()
        if (Tema.velo && !this.abriendo)
            this.DesvelaLuego()
    }
    static MDpi(w, l, m, h) {
        if !this.Mia(h)
            return
        this.dpi := w & 0xFFFF, Gfx.esc := this.dpi / 96 * this.escala / 100
        DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", x := NumGet(l, 0, "int"), "int", y := NumGet(l, 4, "int"), "int", NumGet(l, 8, "int") - x, "int", NumGet(l, 12, "int") - y, "uint", 0x14)
        return 0
    }
    static MCambio(w, l, m, h) {
        if (this.Mia(h) && w = 0x14)                        ; cambió el fondo de pantalla
            Papel.clave := "", SetTimer(this.fCuadro, -1500)
        if (this.Mia(h) && (Tema.modo = "Sistema" || Tema.acento = "Sistema"))
            SetTimer(ObjBindMethod(this, "AplicaTema"), -300)
    }
    static AplicaTema() {
        Tema.Aplica(this.hwnd), this.Refresca()
    }
    static MCursor(w, l, m, h) {
        if (!this.Mia(h) || w != h || (l & 0xFFFF) != 1)
            return
        DllCall("SetCursor", "ptr", DllCall("LoadCursor", "ptr", 0, "ptr", this.cursorI ? 32513 : 32512, "ptr"))
        return 1
    }
    static ayudas := Map("b.ajus", "Ajustes (Ctrl+,)", "b.act", "Actualizar (F5)", "n.hoy", "Pronóstico", "n.aire", "Calidad del aire", "n.ciudades", "Buscar ciudad (Ctrl+F)"), gAy := 0
    static sueltos := 0                                     ; movimientos seguidos con el botón suelto (ver MMueve)
    static AyudaX(x, w) {                                   ; que el cartelito no se salga de la pantalla (a la derecha quedaba cortado)
        m := DllCall("MonitorFromWindow", "ptr", this.hwnd, "uint", 2, "ptr"), mi := Buffer(40, 0), NumPut("uint", 40, mi), DllCall("GetMonitorInfoW", "ptr", m, "ptr", mi)
        return Max(NumGet(mi, 4, "int") + 4, Min(x, NumGet(mi, 12, "int") - w - 4))
    }
    static Ayuda(ver := 1) {                                ; cartelito con el nombre del botón
        if this.gAy
            this.gAy.Destroy(), this.gAy := 0
        id := this.sobre
        if (!ver || !this.ayudas.Has(id) || !this.rects.Has(id) || this.pop || this.dlg || !this.activa || this.presion != "")
            return
        P := Tema.P, k := Gfx.esc, r := this.rects[id], t := this.ayudas[id], w := Round((Gfx.Mide(t, 12.5) + 24) * k), h := Round(30 * k)
        g := this.gAy := Gui("-Caption +ToolWindow +E0x08000020 -DPIScale +Owner" this.hwnd), g.BackColor := Format("{:06X}", P.tarjeta & 0xFFFFFF), g.MarginX := g.MarginY := 0
        dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        g.SetFont("s" Round(12.5 * k * 72 / sis, 1) " c" (P.oscuro ? "F2F2F2" : "1B1B1B"), "Segoe UI"), g.Add("Text", "x0 y0 w" w " h" h " Center 0x200", t)
        b := Buffer(8), NumPut("int", Round((r[1] + r[3] / 2) * k) - w // 2, "int", Round(r[2] > 300 ? (r[2] - 38) * k : (r[2] + r[4] + 6) * k), b), DllCall("ClientToScreen", "ptr", this.hwnd, "ptr", b)
        Tema.Dwm(g.Hwnd, 33, 3), Tema.Dwm(g.Hwnd, 20, P.oscuro), g.Show("NA x" this.AyudaX(NumGet(b, 0, "int"), w) " y" NumGet(b, 4, "int") " w" w " h" h)
    }
    static Busca(x, y) {
        i := this.hits.Length
        while i > 0 {
            q := this.hits[i--]
            if (x >= q.x && x < q.x + q.w && y >= q.y && y < q.y + q.h)
                return q
        }
        return 0
    }
    static MMueve(w, l, m, h) {
        if !this.Mia(h) {
            if (this.sobre != "" && !this.arrastre)
                this.PonSobre(0)
            return
        }
        Critical
        p := this.XY(l), this.mx := p[1], this.my := p[2]
        if this.pc
            this.MuestraBarra()
        ; se soltó el botón y el aviso no llegó: lo corta, pero solo si dos movimientos seguidos lo ven suelto
        ; (justo al apretar, Windows a veces todavía no lo cuenta como apretado)
        this.sueltos := this.arrastre && !Gfx.BotonAbajo() ? this.sueltos + 1 : 0
        if (this.sueltos >= 2) {
            ba := SubStr(this.presion, 1, 6) = "barra.", this.arrastre := 0, this.presion := "", this.sueltos := 0, this.Suelta1(), DllCall("ReleaseCapture"), (ba ? (Rueda.propio := true, this.Refresca(), Rueda.propio := false) : this.Refresca())
            return 0
        }
        if this.sueltos                                     ; la primera vez solo espera: no mueve nada
            return 0
        if this.arrastre {
            this.arrastre.Call(p[1], p[2])
            if (this.presion = "barra.ajus")
                Rueda.Arrastra()
            else
                this.Refresca()
            return 0
        }
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 2, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        this.PonSobre(this.Busca(p[1], p[2]))
        return 0
    }
    static PonSobre(q) {
        id := q ? q.id : "", this.cursorI := q && q.texto
        if (id != this.sobre)
            this.Ayuda(0), SetTimer(this.fAyuda, this.ayudas.Has(id) ? -600 : 0), ant := this.sobre, this.sobre := id, this.RefrescaIds(ant, id)
    }
    static MSale(w, l, m, h) {
        if !this.Mia(h)
            return
        if !this.arrastre
            this.PonSobre(0)
        if (m = 0x2A2)                                      ; al salir del botón, Windows repintaba el marco clásico
            return 0
    }
    ; Con la barra de título siempre puesta, cambiar el título o el ícono hace que Windows
    ; repinte su marco clásico encima de la ventana. Se hace con la ventana "oculta" para él.
    static MSinRepinte(w, l, m, h) {
        if (!this.Mia(h) || !DllCall("IsWindowVisible", "ptr", h))
            return
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", m, "ptr", w, "ptr", l, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        if (DllCall("GetFocus", "ptr") != h)                ; un clic en la ventana le devuelve el teclado
            DllCall("SetFocus", "ptr", h)
        this.Ayuda(0), p := this.XY(l), q := this.Busca(p[1], p[2]), DllCall("SetCapture", "ptr", h)
        this.presion := q ? q.id : ""
        if (this.foco != "" && !this.dlg && !(q && q.id = this.foco))
            this.foco := "", this.Refresca()
        if (q && q.baja)
            q.baja.Call(p[1], p[2], m = 0x203), this.Refresca()
        else if q
            this.RefrescaIds(q.id)
        return 0
    }
    static MSube(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        p := this.XY(l), q := this.Busca(p[1], p[2]), id := this.presion
        this.presion := "", this.arrastre := 0, this.Suelta1()
        DllCall("ReleaseCapture"), Critical("Off")
        if (q && q.id = id && q.fn && (SubStr(id, 1, 3) = "dlg" || id = "w.cerrar"))
            SetTimer(q.fn, -1)                              ; fuera del mensaje del mouse: puede abrir un cuadro de Windows o cerrar el programa
        else if (q && q.id = id && q.fn)
            q.fn.Call()
        (SubStr(id, 1, 6) = "barra.") ? (Rueda.propio := true, this.Refresca(), Rueda.propio := false) : this.Refresca()   ; soltar la barra no cambia la página
        return 0
    }
    static MSuelta(w, l, m, h) {
        if this.Mia(h)
            this.arrastre := 0, this.presion := "", this.Suelta1()
    }
    static MDer(w, l, m, h) {
        if !this.Mia(h)
            return
        p := this.XY(l), this.mx := p[1], this.my := p[2], q := this.Busca(p[1], p[2])
        if (q && q.der)
            q.der.Call(), this.Refresca()
        return 0
    }
    static MRueda(w, l, m, h) {
        Critical
        d := (w << 32 >> 48) / 120, p := this.XYp(l)
        k := ""
        for id, q in this.lim
            if (q.max > 0 && p[1] >= q.x && p[1] < q.x + q.w && p[2] >= q.y && p[2] < q.y + q.h && (!this.pop || id = "pop") && !this.dlg)
                k := id
        if (k != "")
            Rueda.Gira(k, -d * 90)
        return 0
    }
    static MNcMueve(w, l, m, h) {
        if !this.Mia(h)
            return
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 0x12, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        n := w = 9 ? "w.max" : ""
        if (n != this.sobre)
            ant := this.sobre, this.sobre := n, this.gMouse := 0, this.RefrescaIds(ant, n)
        if (w = 9)                                          ; si Windows lo procesa, dibuja el botón clásico encima
            return 0
    }
    static MNcBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        this.pop := 0
        if (w = 9) {
            this.presion := "w.max", this.Refresca()
            return 0
        }
    }
    static MNcSube(w, l, m, h) {
        if (this.Mia(h) && w = 9) {
            this.presion := "", this.Maximiza()
            return 0
        }
    }
    static Maximiza() => this.Estado(DllCall("IsZoomed", "ptr", this.hwnd) ? 9 : 3)
    ; Conservar WS_CAPTION permite pedir las animaciones de Windows. El marco
    ; queda a cargo de MCalcula y MZona durante toda la vida de la ventana.
    static abriendo := false, minimizada := false, copiaCompleta := false
    static fDesvela := ""
    static Vela() {                                         ; fondo liso hasta que el acrílico de Windows esté listo
        if (!Tema.entera || Tema.velo)
            return false
        Tema.velo := true, Tema.opaco := true, Tema.Margen(this.hwnd), this.sucio := "todo"
        return true
    }
    static VelaYa() {                                       ; el fondo liso ya en pantalla, antes de cambiar de tamaño
        if (this.Vela() && Gfx.g && !this.pintando) {
            this.pintando := true
            try
                this.Renderiza(Gfx.w, Gfx.h)
            finally
                this.pintando := false
            this.PresentaYa()
        }
    }
    static Desvela(*) {
        if (!Tema.velo || this.minimizada || DllCall("IsIconic", "ptr", this.hwnd))
            return
        ; primero se dibuja todo ya listo para el efecto y recién después se cambia el fondo de Windows:
        ; si no, por un instante Windows mostraba la ventana vacía (solo con el efecto)
        Tema.velo := false, Tema.opaco := Tema.opacoBase, this.fundido := 1
        if (Gfx.g && !this.pintando) {
            this.pintando := true, this.sucio := "todo"
            try
                this.Renderiza(Gfx.w, Gfx.h)
            finally
                this.pintando := false
        }
        Tema.Margen(this.hwnd), this.PresentaYa()
        if !this.fFunde
            this.fFunde := ObjBindMethod(this, "Funde")
        this.fundT := A_TickCount, SetTimer(this.fFunde, -16)
    }
    static DesvelaLuego() {
        if !this.fDesvela
            this.fDesvela := ObjBindMethod(this, "Desvela")
        SetTimer(this.fDesvela, -350)
    }
    static fundido := 0, fundT := 0, fFunde := 0
    static Funde(*) {                                       ; el fondo liso se va de a poco y aparece el material de Windows
        this.fundido := Max(0, 1 - (A_TickCount - this.fundT) / 380), this.Refresca()
        if (this.fundido > 0)
            SetTimer(this.fFunde, -16)
    }
    static AlternaAnim() {
        this.animV := !this.animV
        Tema.Dwm(this.hwnd, 3, !this.animV)
    }
    ; Al volver de minimizada, Windows a veces muestra la ventana un instante antes de tener su
    ; imagen, y se ve toda blanca. Se la tapa desde que empieza a volver hasta que ya está dibujada.
    static tapaVuelta := false, fDestapa := "", fTermina := "", tVuelta := 0, planB := true
    static TaparVuelta() {
        ; ya no se esconde (cloak): la barra de tareas sacaba el ícono un instante. Con el fondo oscuro
        ; de la clase alcanza; acá solo se fuerza a dibujar todo apenas vuelve.
        this.tapaVuelta := true, this.tVuelta := A_TickCount
        this.Registro("vuelve de minimizada: tapada")
        if !this.fDestapa
            this.fDestapa := ObjBindMethod(this, "Destapa", "seguridad")
        SetTimer(this.fDestapa, -700)
    }
    ; Plan A: solo se destapa cuando la copia cubrió todo el cliente en una sola región
    static TerminaVuelta(*) {
        if !this.tapaVuelta
            return
        if !this.fTermina
            this.fTermina := ObjBindMethod(this, "TerminaVuelta")
        h := this.hwnd
        if (this.pintando || DllCall("IsIconic", "ptr", h)) {
            SetTimer(this.fTermina, -15)
            return
        }
        if Tema.falso {                                     ; vidrio propio: su pintado ya es completo
            this.PresentaYa(), this.Espera("vidrio propio")
            return
        }
        this.PresentaYa()                                   ; dibuja lo que falte, sin borrar
        for c in WinGetControlsHwnd(h)                      ; el texto (RichEdit) se pinta solo: que lo haga ya
            if DllCall("IsWindowVisible", "ptr", c)
                DllCall("RedrawWindow", "ptr", c, "ptr", 0, "ptr", 0, "uint", 0x185)
        this.copiaCompleta := false
        ok := this.CopiaPrevia(h)
        falta := this.FaltaVer(h, &tipo)
        this.Medida(&pw, &ph)
        this.Registro("copia ok=" ok " region=" tipo " sin cubrir=" falta " cliente=" pw "x" ph " buffer=" Gfx.w "x" Gfx.h)
        if (ok && falta = 0)
            this.Espera("copia completa")
        else if (A_TickCount - this.tVuelta < 600)
            SetTimer(this.fTermina, -15)
        else
            this.Destapa("sin copia completa")
    }
    ; Cuántos píxeles del cliente (sin contar los controles hijos) quedan fuera de lo que se puede pintar
    static FaltaVer(h, &tipo) {
        tipo := 0, dc := DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return -1
        sis := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", h, "ptr", r), DllCall("MapWindowPoints", "ptr", h, "ptr", 0, "ptr", r, "uint", 2)
        todo := DllCall("CreateRectRgnIndirect", "ptr", r, "ptr")
        for c in WinGetControlsHwnd(h)
            if DllCall("IsWindowVisible", "ptr", c) {
                q := Buffer(16, 0), DllCall("GetWindowRect", "ptr", c, "ptr", q)
                hr := DllCall("CreateRectRgnIndirect", "ptr", q, "ptr"), DllCall("CombineRgn", "ptr", todo, "ptr", todo, "ptr", hr, "int", 4), DllCall("DeleteObject", "ptr", hr)
            }
        falta := -1
        if (DllCall("GetRandomRgn", "ptr", dc, "ptr", sis, "int", 4) = 1) {
            dif := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
            tipo := DllCall("CombineRgn", "ptr", dif, "ptr", todo, "ptr", sis, "int", 4)
            b := Buffer(16, 0), DllCall("GetRgnBox", "ptr", dif, "ptr", b)
            falta := tipo = 1 ? 0 : (NumGet(b, 8, "int") - NumGet(b, 0, "int")) * (NumGet(b, 12, "int") - NumGet(b, 4, "int"))
            DllCall("DeleteObject", "ptr", dif)
        }
        DllCall("DeleteObject", "ptr", sis), DllCall("DeleteObject", "ptr", todo), DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        return falta
    }
    static Espera(motivo) {                                 ; dos cuadros de DWM antes de mostrarla
        DllCall("GdiFlush")
        try DllCall("dwmapi\DwmFlush")
        try DllCall("dwmapi\DwmFlush")
        this.Destapa(motivo)
    }
    static Destapa(motivo := "", *) {
        if !this.tapaVuelta
            return
        this.tapaVuelta := false, this.Cubre(false)
        SetTimer(this.fDestapa, 0)
        if this.fTermina
            SetTimer(this.fTermina, 0)
        this.Registro("destapada (" motivo ") a los " (A_TickCount - this.tVuelta) " ms")
    }
    static Registro(t) {                                    ; para diagnóstico; sin uso normal
    }
    ; Plan B: el fondo de la clase de la ventana con el color del tema, en vez del blanco
    static pincel := 0
    static PonPincel() {
        if (!this.planB || !this.hwnd)
            return
        c := Tema.P.fondo & 0xFFFFFF, cr := (c & 0xFF) << 16 | c & 0xFF00 | c >> 16
        nuevo := DllCall("gdi32\CreateSolidBrush", "uint", cr, "ptr")
        DllCall("SetClassLongPtrW", "ptr", this.hwnd, "int", -10, "ptr", nuevo, "ptr")
        for c in WinGetControlsHwnd(this.hwnd)              ; el RichEdit borra con el blanco de su clase antes de pintarse oscuro
            DllCall("SetClassLongPtrW", "ptr", c, "int", -10, "ptr", nuevo, "ptr")
        if this.pincel
            DllCall("gdi32\DeleteObject", "ptr", this.pincel)
        this.pincel := nuevo
        this.Registro("pincel de fondo " Format("{:06X}", c))
    }
    static Presenta(maximizada := false) {
        h := this.hwnd, antes := A_IsCritical
        Critical
        this.abriendo := true, this.copiaCompleta := false
        try {
            Tema.Dwm(h, 3, 1), this.Cubre(true), this.Vela()
            this.Medida(&pw, &ph)
            if (!maximizada && pw > 0 && ph > 0 && !this.pintando) {
                this.pintando := true, this.sucio := "todo"
                try
                    this.Renderiza(pw, ph)
                finally
                    this.pintando := false
            }
            if maximizada {
                ; Conservar el rectángulo normal para restaurar. Dibujar ya al
                ; tamaño final del área de trabajo mientras sigue cubierta.
                DllCall("ShowWindow", "ptr", h, "int", 3)
                if (!DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h))
                    DllCall("ShowWindow", "ptr", h, "int", 3)
            } else {
                ; SWP_SHOWWINDOW | NOZORDER | NOMOVE | NOSIZE: se activa todavía tapada,
                ; así Windows no recalcula el marco (borde blanco) después de destaparla.
                ; El primer cuadro se copia antes de entregar el foco.
                if !DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x47)
                    DllCall("ShowWindow", "ptr", h, "int", 5)
            }
            this.PresentaYa()
            try DllCall("dwmapi\DwmFlush")
        } finally {
            this.abriendo := false
            this.Cubre(false), Tema.Dwm(h, 3, !this.animV)
            if Tema.velo
                this.DesvelaLuego()
            Critical(antes)
        }
    }
    static PresentaYa() {
        ; RDW_INVALIDATE | RDW_NOERASE | RDW_UPDATENOW | RDW_ALLCHILDREN
        DllCall("RedrawWindow", "ptr", this.hwnd, "ptr", 0, "ptr", 0, "uint", 0x1A1)
        DllCall("GdiFlush")
    }
    static MBorra(w, l, m, h) {
        if !this.Mia(h)
            return
        ; A veces WM_ERASEBKGND se adelanta a WM_WINDOWPOSCHANGED. El DC
        ; pertenece a Windows y puede cubrir solo una parte del cliente.
        if (w && (this.abriendo || this.minimizada))
            this.CopiaPrevia(h, w)
        return 1
    }
    static MPosCambiada(w, l, m, h) {
        if !this.Mia(h)
            return
        if DllCall("IsIconic", "ptr", h)
            this.minimizada := true, this.copiaCompleta := false
        else if (this.minimizada || this.abriendo)
            this.CopiaPrevia(h)
        ; Sin valor entero para que DefWindowProc envíe WM_SIZE y WM_MOVE.
    }
    static CopiaPrevia(h, prestado := 0) {
        if (this.copiaCompleta || this.pintando || !Gfx.g || Tema.falso || this.escUsada != Gfx.esc)
            return false
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h))
            return false
        this.Medida(&pw, &ph)
        if (Gfx.w != pw || Gfx.h != ph)
            return false
        dc := prestado ? prestado : DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return false
        try {
            r := Buffer(16, 0)
            tipo := DllCall("GetClipBox", "ptr", dc, "ptr", r)
            if (tipo < 2)
                return false
            if !DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", pw, "int", ph, "ptr", Gfx.hdc, "int", 0, "int", 0, "uint", 0xCC0020)
                return false
            DllCall("GdiFlush")
            this.copiaCompleta := tipo = 2 && !NumGet(r, 0, "int64") && NumGet(r, 8, "int") = pw && NumGet(r, 12, "int") = ph
            return true
        } finally {
            if !prestado
                DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static Estado(n) {                                      ; 6 minimizar · 3 maximizar · 9 restaurar
        this.pop := 0
        if ((n = 3 || n = 9) && !DllCall("IsIconic", "ptr", this.hwnd))
            this.VelaYa()                                   ; fondo liso durante el cambio de tamaño: el efecto de Windows aparece después, de a poco
        if (n != 6 && DllCall("IsIconic", "ptr", this.hwnd))
            this.VidrioAntes()
        DllCall("ShowWindow", "ptr", this.hwnd, "int", n)
        if (n != 6)
            this.Refresca()
    }
    static VidrioAntes() {
        if (!Papel.Vivo() || !Gfx.g || (q := StrSplit(Papel.reg, "|")).Length < 2)
            return
        try {                                               ; todavía no se ve: se puede copiar la pantalla sin que salga ella misma
            Papel.PonAfin(this.hwnd, true), Papel.afinT := 0, Papel.reg := "", Papel.kPrev := ""
            Papel.Captura(Integer(q[1]), Integer(q[2]))
        }
        Papel.afinT := A_TickCount + 150
    }
    static MSistema(w, l, m, h) {
        if !this.Mia(h)
            return
        k := w & 0xFFF0, n := k = 0xF020 ? 6 : k = 0xF030 ? 3 : k = 0xF120 ? 9 : 0
        if n {
            this.Estado(n)
            return 0
        }
    }
    static Adelanta(x, y) {
        this.previo := "", this.Medida(&pw, &ph)
        WinGetPos(&vx, &vy, , , this.hwnd)
        if (vx = x && vy = y || !Gfx.g || Gfx.w != pw || Gfx.h != ph || this.sucio = "todo" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        Papel.Junta(0, 0, pw, ph, x, y), this.previo := x "|" y
        if GetKeyState("LButton", "P")                      ; arrastrando: espera al comienzo de un cuadro, así el movimiento y el fondo salen juntos
            try DllCall("dwmapi\DwmFlush")
    }
    static MMovida(w, l, m, h) {
        if (!this.Mia(h) || !Tema.falso)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), k := this.previo, this.previo := ""
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {      ; ya lo armó Adelanta antes de moverse
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (Papel.Vivo() && Gfx.g && !this.pintando && this.sucio = "" && Papel.lista == Papel.Llave(h)) {
            ; vidrio en vivo: mientras se arrastra, Windows no deja correr los temporizadores ni siempre redibuja,
            ; así que en cada movimiento se copia lo de atrás y se dibuja acá mismo
            Critical
            Papel.Junta(0, 0, Gfx.w, Gfx.h, NumGet(b, 0, "int"), NumGet(b, 4, "int"))
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0), DllCall("UpdateWindow", "ptr", h)
    }
    static Late() {
        if (!this.activa || this.foco = "" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        this.parpadeo := !this.parpadeo, this.RefrescaIds(this.foco)
    }

    ; ── Teclado ────────────────────────────────────────────────────────
    static MTecla(vk, l, m, h) {
        if (!this.Mia(h) && h != this.vh)
            return
        c := GetKeyState("Ctrl", "P") || GetKeyState("Ctrl"), a := GetKeyState("Alt", "P") || GetKeyState("Alt"), s := GetKeyState("Shift", "P") || GetKeyState("Shift")
        if this.Tecla(vk, c, a, s, l & 0x40000000 != 0)
            return 0
    }
    static MLetra(w, l, m, h) {
        if (!this.Mia(h) && h != this.vh)
            return
        if (this.foco = "" || w < 32 || w = 127 || !this.eds.Has(this.foco) || this.pop)
            return 0
        this.eds[this.foco].Mete(Chr(w)), this.CambioCampo()
        return 0
    }
    static CambioCampo() {
        this.parpadeo := true
        if (this.foco = "busca")
            this.scr["main"] := 0, this.Filtra()
        if (this.foco = "ciudad")
            this.BuscaC()
        this.Refresca()
    }
    static TeclaCampo(vk, c, s) {
        e := this.eds[this.foco], n := StrLen(e.t)
        switch vk {
            case 0x25: e.Mueve(e.a != e.c && !s ? Min(e.a, e.c) : c ? this.Palabra(e, -1) : e.c - 1, s)
            case 0x27: e.Mueve(e.a != e.c && !s ? Max(e.a, e.c) : c ? this.Palabra(e, 1) : e.c + 1, s)
            case 0x24: e.Mueve(0, s)
            case 0x23: e.Mueve(n, s)
            case 0x08, 0x2E:
                if (c && e.a = e.c)
                    e.a := this.Palabra(e, vk = 0x08 ? -1 : 1)
                vk = 0x08 ? e.Atras() : e.Supr()
                return (this.CambioCampo(), true)
            case 0x0D:
                if this.dlg
                    return (this.Responde(1), true)
                this.foco := ""
            default:
                if !c
                    return false
                switch vk {
                    case 0x41: e.a := 0, e.c := n
                    case 0x43, 0x58:
                        if (e.a != e.c) {
                            A_Clipboard := e.Sel
                            if (vk = 0x58)
                                e.Guarda(), e.Quita(), this.CambioCampo()
                        }
                    case 0x56:
                        x := RegExReplace(A_Clipboard, "[\r\n\t]+", " "), e.Mete(SubStr(x, 1, 2000)), this.CambioCampo()
                    case 0x5A: e.Deshace(), this.CambioCampo()
                }
        }
        this.parpadeo := true, this.Refresca()
        return true
    }
    static Palabra(e, d) {
        if (d < 0)
            return RegExMatch(Sano(SubStr(e.t, 1, e.c)), "\S+\s*$", &g) ? g.Pos - 1 : 0
        return RegExMatch(e.t, "\S+\s*", &g, e.c + 1) ? g.Pos + g.Len - 1 : StrLen(e.t)
    }
    static TeclaMenu(vk, c, a, s) {
        if (q := this.pop) {
            n := q.items.Length
            switch vk {
                case 0x1B: this.pop := 0
                case 0x26, 0x28:
                    i := q.cur, d := vk = 0x26 ? -1 : 1
                    loop n {
                        i := i = 0 && d < 0 ? n : Mod(i - 1 + d + n, n) + 1
                        if this.Vale(q.items[i])
                            break
                    }
                    q.cur := i, this.PopVe()
                case 0x0D, 0x20:
                    if (q.cur && this.Vale(q.items[q.cur]))
                        this.PopElige(q.cur)
            }
            this.Refresca()
            return true
        }
        q := this.dlg
        if (vk = 0x09 && q.campos.Length > 1) {
            for x in q.campos
                if (x[1] = q.campo) {
                    q.campo := q.campos[Mod(A_Index, q.campos.Length) + 1][1]
                    break
                }
            e := this.eds[q.campo], e.a := 0, e.c := StrLen(e.t), this.foco := q.campo, this.Refresca()
            return true
        }
        if (vk = 0x1B)
            return (this.Responde(q.bot.Length), true)      ; Esc es siempre el último botón: cancelar
        if (q.campo != "") {
            for x in q.campos                               ; se eligió otro campo con el mouse
                if (x[1] = this.foco)
                    q.campo := x[1]
            this.foco := q.campo
        }
        if (q.campo != "" && vk != 0x09 && vk != 0x0D)
            return this.TeclaCampo(vk, c && !a, s)
        switch vk {
            case 0x0D, 0x20: this.Responde(q.cur)
            case 0x09, 0x27, 0x25: q.cur := Mod(q.cur - 1 + (vk = 0x25 || vk = 0x09 && s ? q.bot.Length - 1 : 1), q.bot.Length) + 1, this.Refresca()
        }
        return !(a && !c)
    }

    ; ── Menús y piezas ─────────────────────────────────────────────────
    static I(t, k, fn, on := 0, si := true) => {t: t, k: k, fn: fn, on: on, si: si}
    static Ajustes(*) {
        this.pop := 0, this.foco := "", this.vista := this.vista = "ajus" ? "edit" : "ajus", this.Refresca()
    }
    static Vale(q) => q is Object ? q.si : q != "-"
    static Alto(q) => q is Object ? (q.HasOwnProp("al") ? q.al : 32) : q != "-" ? 32 : 9
    static Menu(id, x, y, L, w := 0, cur := 0, arriba := false) {
        this.Medida(&pw, &ph), H1 := ph / Gfx.esc, W1 := pw / Gfx.esc, an := w, al := 8
        for q in L {
            al += this.Alto(q)
            if q is Object
                an := Max(an, Gfx.Mide(q.t, 13) + (q.k = "" ? 0 : Gfx.Mide(q.k, 12) + 30) + 58)
            else
                an := Max(an, Gfx.Mide(q, 14) + 58)
        }
        an := Min(an, W1 - 16), tot := al, al := Min(al, H1 - 60)
        if arriba
            y := Max(44, y - al)
        else if (y + al > H1 - 8)
            y := id = "ctx" && y - al >= 44 ? y - al : Max(44, H1 - 8 - al)
        this.scr["pop"] := 0, this.lim["pop"] := {x: 0, y: 0, w: 0, h: 0, max: Max(0, tot - al)}
        this.pop := {id: id, x: Max(8, Min(x, W1 - an - 8)), y: y, w: an, h: al, items: L, cur: cur, tot: tot}, this.PopVe()
    }
    static PopAbre(id, x, y, w, h, items, act, fn, *) {
        L := []
        for t in items
            L.Push(this.I(t, "", this.EligeFn(fn, A_Index), A_Index = act))
        this.Medida(&pw, &ph), al := items.Length * 32 + 8, H1 := ph / Gfx.esc
        this.Menu(id, x, y + h + 4 + al > H1 - 8 ? Max(44, y - al - 4) : y + h + 4, L, w, act)
    }
    static EligeFn(fn, i) => () => fn.Call(i)
    static PopVe() {                                        ; mantiene visible la opción marcada
        q := this.pop, y := 0
        if !q.cur
            return
        loop q.cur - 1
            y += this.Alto(q.items[A_Index])
        s := this.scr.Get("pop", 0)
        this.scr["pop"] := Max(0, Min(this.lim["pop"].max, y < s ? y : y + 40 > s + q.h ? y + 40 - q.h : s))
    }
    static PopElige(i) {
        f := this.pop.items[i].fn, this.pop := 0, SetTimer(() => (f.Call(), this.Refresca()), -1)
    }
    static PintaPop(W, H) {
        P := Tema.P, q := this.pop
        this.Hit("pop.fondo", 0, 0, W, H, 0, (*) => this.pop := 0, , (*) => this.pop := 0)
        this.Sombra(q.x, q.y, q.w, q.h)
        this.Hit("pop.caja", q.x, q.y, q.w, q.h)
        s := this.scr.Get("pop", 0), this.lim["pop"] := {x: q.x, y: q.y, w: q.w, h: q.h, max: Max(0, q.tot - q.h)}
        this.Clip(q.x, q.y + 1, q.w, q.h - 2), y := q.y + 4 - s
        for t in q.items {
            al := this.Alto(t)
            if (al = 9)
                Gfx.Linea(q.x + 10, y + 4.5, q.x + q.w - 10, y + 4.5, P.divisor)
            else if (y < q.y + q.h && y + al > q.y) {
                if t.si
                    this.Fondo("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, 5, A_Index = q.cur ? P.sel : 0)
                aw := t.k = "" ? 0 : Gfx.Mide(t.k, 12)
                Gfx.Texto(t.t, q.x + 14, y, q.w - 46 - aw, al - 1, t.HasOwnProp("tam") ? t.tam : 13, t.si ? P.texto : P.texto3 & 0xFFFFFF | 0x55000000, 0, "n", true)
                if aw
                    Gfx.Texto(t.k, q.x + q.w - 14 - aw - (t.on ? 22 : 0), y, aw + 4, al - 1, 12, P.texto3)
                if t.on
                    Gfx.Icono("ok", q.x + q.w - 31, y + (al - 16) / 2, 15, P.acento, 1.6)
                if t.si
                    this.Hit("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, ObjBindMethod(this, "PopElige", A_Index))
            }
            y += al
        }
        this.ClipFin(), this.Barra("pop")
    }
    static Sombra(x, y, w, h) {
        loop 5
            Gfx.Caja(x - A_Index, y - A_Index + 3, w + A_Index * 2, h + A_Index * 2, 8 + A_Index, 0x0C000000)
        Gfx.Caja(x, y, w, h, 8, Tema.P.tarjeta), Gfx.Borde(x, y, w, h, 8, Tema.P.borde)
    }
    static PintaDlg(W, H) {
        P := Tema.P, q := this.dlg, an := Min(440, W - 40), L := q.txt = "" ? [] : this.Parte(Lengua.Lineas(q.txt), an - 48, 13.5)   ; se traduce entero y después se corta
        Gfx.Caja(0, 0, W, H, 0, P.oscuro ? 0x78000000 : 0x40000000), this.Hit("dlg.fondo", 0, 0, W, H)
        al := 128 + L.Length * 20, x := (W - an) / 2
        for c in q.campos
            al += c[2] = "" ? 46 : 70
        y := Max(20, (H - al) / 2 - 20)
        this.Sombra(x, y, an, al)
        Gfx.Texto(q.tit, x + 24, y + 18, an - 48, 30, 18, P.texto, 0, "s"), yy := y + 58
        for t in L
            Gfx.TextoC(t, x + 24, yy, an - 44, 20, 13.5, P.texto2), yy += 20
        for c in q.campos {
            if (c[2] != "")
                Gfx.Texto(c[2], x + 24, yy - 4, an - 48, 22, 13.5, P.texto2), yy += 24
            this.Campo(c[1], x + 24, yy, an - 48, 36), yy += 46
        }
        n := q.bot.Length, bw := n = 1 ? 130 : (an - 48 - (n - 1) * 8) / n, bx := n = 1 ? x + an - 154 : x + 24
        for b in q.bot {
            id := "dlg" A_Index, pr := A_Index = 1
            this.Fondo(id, bx, y + al - 54, bw, 34, 6, pr ? P.acento : P.num)
            Gfx.Borde(bx, y + al - 54, bw, 34, 6, A_Index = q.cur && q.campo = "" ? P.texto : P.borde, A_Index = q.cur && q.campo = "" ? 1.6 : 1)
            Gfx.Texto(b[1], bx, y + al - 55, bw, 34, 13.5, pr ? P.enAcento : P.texto, 1, pr ? "s" : "n")
            this.Hit(id, bx, y + al - 54, bw, 34, ObjBindMethod(this, "Responde", A_Index)), bx += bw + 8
        }
    }
    static Siempre() {
        this.fijada := !this.fijada, WinSetAlwaysOnTop(this.fijada, this.hwnd)
        this.Aviso(this.fijada ? "Siempre visible: activado" : "Siempre visible: desactivado")
    }
    static Aviso(t) {
        this.avisoT := t, SetTimer(this.fAviso, StrLen(t) > 60 ? -5500 : -3200), this.Refresca()
    }
    static FinAviso() {
        this.avisoT := "", this.Refresca()
    }
    static Hit(id, x, y, w, h, fn := 0, baja := 0, texto := false, der := 0) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := x2 - x, h := y2 - y
            if (w <= 0 || h <= 0)
                return
        }
        this.hitsN.Push({id: id, x: x, y: y, w: w, h: h, fn: fn, baja: baja, texto: texto, der: der})
    }
    static Clip(x, y, w, h) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := Max(0, x2 - x), h := Max(0, y2 - y)
        }
        this.clips.Push([x, y, w, h]), Gfx.Recorte(x, y, w, h)
    }
    static ClipFin() {
        if this.clips.Length
            this.clips.Pop()
        if this.clips.Length
            Gfx.Recorte(this.clips[-1]*)
        else
            Gfx.SinRecorte()
    }
    static Brillo(id) {                                     ; 0..1, transición suave al pasar el mouse
        obj := this.sobre == id, v := this.anim.Get(id, 0)
        if (obj && v < 1)
            v := Min(1, v + (this.animV ? this.dt / 90 : 1)), this.animando := true
        else if (!obj && v > 0)
            v := Max(0, v - (this.animV ? this.dt / 160 : 1)), this.animando := true
        if v
            this.anim[id] := v
        else if this.anim.Has(id)
            this.anim.Delete(id)
        return v
    }
    static Fondo(id, x, y, w, h, r, base := 0) {
        P := Tema.P
        if Gfx.Fuera(x, y, w, h)
            return
        if base
            Gfx.Caja(x, y, w, h, r, base)
        if (this.presion == id && this.sobre == id)
            Gfx.Caja(x, y, w, h, r, P.aprieta)
        else if (v := this.Brillo(id))
            Gfx.Caja(x, y, w, h, r, (Round((P.sobre >> 24) * v) << 24) | (P.sobre & 0xFFFFFF))
    }
    static BIcono(id, x, y, w, h, ic, fn, on := false, tam := 16, r := 6) {
        this.Fondo(id, x, y, w, h, r, on ? Tema.P.sel : 0)
        Gfx.Icono(ic, x + (w - tam) / 2, y + (h - tam) / 2, tam, on ? Tema.P.acento : Tema.P.texto2, 1.35)
        this.Hit(id, x, y, w, h, fn)
    }
    static Campo(id, x, y, w, h, mono := false, mal := false) {
        P := Tema.P, e := this.eds[id], f := this.foco = id
        this.Fondo(id, x, y, w, h, 6, P.campo)
        Gfx.Borde(x, y, w, h, 6, mal ? P.peligro : f ? P.acento : P.borde, f || mal ? 1.4 : 1)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "CampoBaja", id), true)
        e.Dibuja(x + 11, y, w - 22, h, 15, mono ? "m" : "n", P.texto, false, f)
    }
    static CampoBaja(id, x, y, doble) {
        e := this.eds[id], this.foco := id, this.parpadeo := true
        this.TomaTexto(e, x, doble)
    }
    static TomaTexto(e, x, doble) {
        if doble
            e.a := 0, e.c := StrLen(e.t)
        else
            e.c := e.a := e.PosDe(x), this.arrastre := (mx, my) => e.c := e.PosDe(mx)
    }
    static Combo(id, x, y, w, h, items, act, fn) {          ; lista desplegable
        P := Tema.P, ab := this.pop && this.pop.id = id
        this.Fondo(id, x, y, w, h, 6, P.num), Gfx.Borde(x, y, w, h, 6, ab ? P.texto3 : P.borde)
        Gfx.Texto(act ? items[act] : "", x + 11, y, w - 38, h, 14, P.texto, 0, "n", true)
        Gfx.Icono("combo", x + w - 27, y + (h - 15) / 2, 15, P.texto2, 1.3)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "PopAbre", id, x, y, w, h, items, act, fn))
    }
    static Barra(k) {                                       ; barra de desplazamiento fina
        r := this.lim[k]
        if (r.max <= 0)
            return
        al := Max(24, r.h * r.h / (r.h + r.max)), y := r.y + 3 + (r.h - 6 - al) * this.scr.Get(k, 0) / r.max
        id := "barra." k, an := this.presion = id || this.sobre = id ? 6 : 3
        Gfx.Caja(r.x + r.w - 4 - an, y, an, al, an / 2, Tema.P.texto3)
        this.Hit(id, r.x + r.w - 14, r.y, 14, r.h, 0, ObjBindMethod(this, "BarraBaja", k, al))
    }
    static BarraBaja(k, al, x, y, doble) {                  ; arrastrar la barra con el mouse
        r := this.lim[k], util := r.h - 6 - al, y0 := r.y + 3 + util * this.scr.Get(k, 0) / r.max
        d := y >= y0 && y <= y0 + al ? y - y0 : al / 2
        mv(mx, my) {
            this.scr[k] := Max(0, Min(r.max, (my - d - r.y - 3) / Max(1, util) * r.max))
        }
        mv(x, y), this.arrastre := mv
    }
    static AbreZona(k, x, y, w, h) {
        this.zona := {x: x, y: y, w: w, h: h}, this.Clip(x, y, w, h)
        mx := this.limV.Has(k) ? this.limV[k].max : 0
        this.scr[k] := Max(0, Min(this.scr.Get(k, 0), mx))
        return y - this.scr[k] + 0.002                      ; así lo que cae justo entre dos píxeles redondea siempre para el mismo lado
    }
    static CierraZona(k, yFin) {
        z := this.zona, tot := Round(yFin - (z.y - this.scr[k]) - 0.002, 3)
        this.ClipFin()
        this.lim[k] := {x: z.x, y: z.y, w: z.w, h: z.h, max: Max(0, tot - z.h), s0: this.scr[k]}
        this.Barra(k)
        if (this.scr[k] > this.lim[k].max)
            this.sigue := true
    }
    static Titulo(t, sub, x, y) {
        Gfx.Texto(t, x, y + 16, 500, 32, 22, Tema.P.texto, 0, "s")
        Gfx.Texto(sub, x, y + 48, 900, 20, 13, Tema.P.texto3)
        return y + 78
    }
    static Ind(L, v, no := 1) {
        for q in L
            if (q = v)
                return A_Index
        return no
    }
    static Llave(id, x, y, on, fn) {
        P := Tema.P
        this.Fondo(id, x, y, 42, 22, 11, on ? P.acento : P.campo)
        if !on
            Gfx.Borde(x, y, 42, 22, 11, P.texto3)
        Gfx.Punto(x + (on ? 31 : 11), y + 11, on ? 7 : 6, on ? P.enAcento : P.texto2)
        this.Hit(id, x - 4, y - 6, 50, 34, fn)
    }
    static PonMotor(i, *) {
        Tema.motor := this.origenes[i], Tema.falla := false, Papel.clave := "", this.AplicaTema()
    }
    static PonTema(k, L, i) {
        Tema.%k% := L[i], this.AplicaTema()
    }
    static PonLetra(i) {
        Gfx.letra := i = 2 ? "Suave" : "Nítido", this.Refresca()
    }
    static PonZoom(i) {
        this.escala := this.zooms[i], Gfx.esc := this.dpi / 96 * this.escala / 100, this.Refresca()
        if DllCall("IsZoomed", "ptr", this.hwnd)            ; maximizada: conserva su tamaño
            return
        r := Buffer(16), DllCall("GetWindowRect", "ptr", this.hwnd, "ptr", r), mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", this.hwnd, "uint", 2, "ptr"), "ptr", mi)
        a := []
        loop 4
            a.Push(NumGet(mi, 16 + A_Index * 4, "int"))
        x := NumGet(r, 0, "int"), y := NumGet(r, 4, "int"), an := NumGet(r, 8, "int") - x, al := NumGet(r, 12, "int") - y
        w := Max(an, Min(a[3] - a[1], Round(620 * Gfx.esc))), h := Max(al, Min(a[4] - a[2], Round(480 * Gfx.esc)))
        if (w != an || h != al)                             ; solo crece si quedó más chica que el mínimo
            DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", Max(a[1], Min(x, a[3] - w)), "int", Max(a[2], Min(y, a[4] - h)), "int", w, "int", h, "uint", 0x14)
    }
    static PonAc(n) {
        Tema.acento := n, this.AplicaTema()
    }
    static VidrioFn(k) => (v) => this.PonVidrio(k, Round(v * 100))
    static PonVidrio(k, v := "") {                          ; v vacío: da vuelta una llave
        if (k = "vidrioWin") {                              ; cambia el motor: se vuelve a aplicar el material
            Tema.vidrioWin := v, this.AplicaTema(), SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
            return
        }
        if (k = "todo") {                                   ; vuelve a los valores de fábrica
            for cl, d in Tema.vidrioD
                Tema.%cl% := d
            Tema.Arma(), Papel.reg := "", this.Refresca()
        } else if (v = "") {
            Tema.%k% := !Tema.%k%
            if (k = "vivo")
                this.AplicaTema()                           ; cambia si la ventana sale o no en las capturas
            else
                Papel.reg := "", this.Refresca()
        } else if (Tema.%k% != v) {
            Tema.%k% := v, Papel.reg := ""
            if (k = "capa" || k = "tinte" && Tema.UsaWindows())     ; cambian los colores de los fondos
                Tema.Arma()
            this.Refresca()
        }
        SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
    }
    static BTexto(id, x, y, w, h, t, fn, pr := false, ic := "", si := true) {      ; botón con texto
        P := Tema.P
        this.Fondo(id, x, y, w, h, 6, pr ? P.acento : P.num), Gfx.Borde(x, y, w, h, 6, P.borde), c := pr ? P.enAcento : si ? P.texto : P.texto3
        if (ic != "") {
            an := Gfx.Mide(t, 13.5) + 24, Gfx.Icono(ic, x + (w - an) / 2, y + (h - 16) / 2, 16, c, 1.4), Gfx.Texto(t, x + (w - an) / 2 + 23, y - 1, an, h, 13.5, c, 0, pr ? "s" : "n")
        } else
            Gfx.Texto(t, x, y - 1, w, h, 13.5, c, 1, pr ? "s" : "n", true)
        this.Hit(id, x, y, w, h, si ? fn : 0)
    }
    static Desliza(id, x, y, w, v, fn) {                    ; control deslizante de 0 a 1
        P := Tema.P, v := Max(0, Min(1, v)), px := x + 7 + (w - 14) * v, enc := this.sobre == id || this.presion == id
        Gfx.Caja(x + 4, y - 2, w - 8, 4, 2, P.texto3 & 0xFFFFFF | 0x60000000), Gfx.Caja(x + 4, y - 2, Max(4, px - x - 4), 4, 2, P.acento)
        Gfx.Punto(px, y, 7.5, P.tarjeta), Gfx.Aro(px, y, 7.5, P.borde, 1), Gfx.Punto(px, y, enc ? 5.4 : 4.4, P.acento)
        this.Hit(id, x - 4, y - 14, w + 8, 28, 0, ObjBindMethod(this, "DeslizaBaja", x, w, fn))
    }
    static DeslizaBaja(x, w, fn, mx, my, doble) {
        mv := (ax, ay) => fn.Call(Max(0, Min(1, (ax - x - 7) / (w - 14))))
        mv.Call(mx, my), this.arrastre := mv
    }

    static Redondo(id, cx, cy, r, ic, fn, col := 0, tinta := 0) {
        P := Tema.P
        this.Fondo(id, cx - r, cy - r, r * 2, r * 2, r, col ? col : P.num)
        if !col
            Gfx.Aro(cx, cy, r, P.borde, 1)
        c := tinta ? tinta : P.texto, k := r * 0.36
        switch ic {
            case "play", "seguir": Gfx.Poli([cx - k * 0.72, cy - k * 1.05, cx + k * 1.12, cy, cx - k * 0.72, cy + k * 1.05], c)
            case "pausa": Gfx.Caja(cx - k * 0.9, cy - k, k * 0.62, k * 2, 1.5, c), Gfx.Caja(cx + k * 0.28, cy - k, k * 0.62, k * 2, 1.5, c)
            case "alto": Gfx.Caja(cx - k * 0.9, cy - k * 0.9, k * 1.8, k * 1.8, 2.5, c)
            default: Gfx.Icono(ic, cx - r * 0.42, cy - r * 0.42, r * 0.84, col ? c : P.texto2, 1.5)
        }
        this.Hit(id, cx - r, cy - r, r * 2, r * 2, fn)
    }
    static FinPinta(zona) {
        if zona
            this.ClipFin(), Gfx.Zona()
        else {
            this.hits := this.hitsN, this.rects := Map()
            for q in this.hits
                this.rects[q.id] := [q.x, q.y, q.w, q.h]
            viejos := []
            for id in this.anim
                if !this.rects.Has(id)
                    viejos.Push(id)
            for id in viejos
                this.anim.Delete(id)
        }
    }
    ; ── Dibujo ─────────────────────────────────────────────────────────
    static Pinta(W, H, zona := 0) {
        P := Tema.P, this.hitsN := [], this.clips := [], this.limV := this.lim
        if !zona
            this.lim := Map()
        Gfx.Zona(zona)
        if zona
            this.Clip(zona*)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", Gfx.g, "int", Gfx.Suavizado())
        Gfx.Limpia(Tema.opaco ? (P.fondo | 0xFF000000) : P.fondo)
        if (this.fundido > 0 && !Tema.opaco)
            Gfx.Caja(0, 0, W, H, 0, (Round(this.fundido * 255) << 24) | (P.fondo & 0xFFFFFF))
        vidrio := Tema.material = "HyperGlass" && !Tema.opaco
        if vidrio
            Gfx.Degrade(0, 0, W, this.vista = "ajus" ? 43 : 130, 0, P.oscuro ? 0x20FFFFFF : 0x50FFFFFF, 0x00FFFFFF)   ; en Ajustes, solo la barra: si no, al deslizar se veía una franja
        Cielo.Sol(23, 21, 9, P.acento), Gfx.Texto(this.nombre, 40, 4, 260, 34, 13, P.texto, 0, "n")
        for q in [["w.cerrar", "cerrar", () => this.Cierra()], ["w.max", DllCall("IsZoomed", "ptr", this.hwnd) ? "rest" : "maxi", 0], ["w.min", "min", () => this.Estado(6)]] {
            x := W - 44 * A_Index
            if (A_Index = 1) {
                if (v := this.Brillo(q[1]))
                    Gfx.Caja(x, 0, 60, 34, 0, (Round(v * 255) << 24) | 0xC42B1C)
                c := v > 0.5 ? 0xFFFFFFFF : P.texto
            } else
                this.Fondo(q[1], x, 0, 44, 34, 0), c := P.texto
            Gfx.Icono(q[2], x + 15, 10, 14, c, 1.1), this.Hit(q[1], x, 0, 44, 34, q[3])
        }
        this.BIcono("b.ajus", W - 176, 5, 34, 30, "ajus", () => this.Ajustes(), this.vista = "ajus")
        this.BIcono("b.act", W - 214, 5, 34, 30, "actualizar", () => this.Turno(true), false)
        Actualiza.Arriba(W - 224, 7)
        if (Actualiza.est = "hay")
            Gfx.Punto(W - 148, 11, 4, P.acento)
        lw := W >= 760 ? 236 : 62
        this.Lado(lw, H)
        Gfx.Caja(lw, 42, W - lw + 20, H, 9, P.panel), Gfx.Borde(lw, 42, W - lw + 20, H, 9, P.borde)
        x := lw + 1, w1 := W - lw - 1, h1 := H - 43
        this.Clip(x, 43, w1, h1)
        if (this.vista = "ajus")
            this.VAjus(x, 43, w1, h1)
        else
            switch this.sec {
                case "aire": this.VAire(x, 43, w1, h1)
                case "ciudades": this.VCiudades(x, 43, w1, h1)
                default: this.VHoy(x, 43, w1, h1)
            }
        this.ClipFin()
        if this.maxi {
        } else if vidrio
            Gfx.Borde(0, 0, W, H, 8, P.oscuro ? 0x38FFFFFF : 0x90FFFFFF, 1.2)
        else if !Tema.opaco
            Gfx.Borde(0, 0, W, H, 8, P.borde)
        if (this.avisoT != "") {
            an := Min(W - 40, Gfx.Mide(this.avisoT, 13) + 36), x := (W - an) / 2, y := H - 60
            this.Sombra(x, y, an, 34), Gfx.Texto(this.avisoT, x + 12, y - 1, an - 24, 34, 13, P.texto, 1, "n", true)
        }
        if this.dlg
            this.PintaDlg(W, H)
        if this.pop
            this.PintaPop(W, H)
        this.FinPinta(zona)
    }
    static Lado(lw, H) {
        P := Tema.P, y := 50, an := lw > 100
        for q in [["hoy", "sol", "Pronóstico"], ["aire", "hoja", "Calidad del aire"], ["ciudades", "pin", "Ciudades"]] {
            on := this.sec = q[1] && this.vista = "edit", id := "n." q[1]
            this.Fondo(id, 6, y, lw - 12, 40, 6, on ? P.sel : 0)
            if on
                Gfx.Caja(6, y + 12, 3, 16, 1.5, P.acento)
            Gfx.Icono(q[2], an ? 18 : (lw - 18) / 2, y + 11, 18, on ? P.acento : P.texto2, 1.5)
            if an
                Gfx.Texto(q[3], 48, y - 1, lw - 60, 40, 14, P.texto, 0, on ? "s" : "n", true)
            this.Hit(id, 6, y, lw - 12, 40, this.SecFn(q[1])), y += 44
        }
        if (!an || !this.ciudades.Length)
            return
        Gfx.Caja(12, y + 3, lw - 24, 1, 0, P.borde), y += 14
        for i, c in this.ciudades {                         ; las ciudades, para pasar de una a otra
            if (y + 50 > H - 8)
                break
            id := "nc" i, on := i = this.sel && this.vista = "edit" && this.sec != "ciudades", d := this.datos.Get(this.Clave(c), 0)
            this.Fondo(id, 6, y, lw - 12, 48, 7, on ? P.sel : 0)
            if d
                Cielo.Dibuja(d.cur.cod, d.cur.dia, 14, y + 8, 32), Gfx.TextoC(this.TempV(c, d), lw - 64, y, 48, 48, 15, P.texto, 2, "s")
            Gfx.TextoC(c.nom, 54, y + 5, lw - 122, 22, 13.5, P.texto, 0, on ? "s" : "n", true)
            Gfx.TextoC(c.auto ? Tr("Tu ubicación") : c.pais, 54, y + 25, lw - 122, 18, 11.5, P.texto3, 0, "n", true)
            this.Hit(id, 6, y, lw - 12, 48, this.CiudadFn(i), 0, false, this.MenuCiudadFn(i)), y += 52
        }
    }
    static SecFn(s) => () => (this.vista := "edit", this.sec := s, this.dia := 0, this.scr["main"] := 0, s = "ciudades" ? (this.foco := "ciudad", this.parpadeo := true) : 0, this.Refresca())
    static CiudadFn(i) => () => (this.vista := "edit", this.sel := i, this.dia := 0, this.sec := this.sec = "ciudades" ? "hoy" : this.sec, this.scr["main"] := 0, this.PonIconoT(), this.Viejo(15) ? this.Trae(this.Ciudad()) : 0, this.GuardaCfg(), this.Refresca())
    static MenuCiudadFn(i) => () => this.Menu("ciu", this.mx, this.my, [this.I("Ver el pronóstico", "", this.CiudadFn(i)), this.I("Hacerla la principal", "", () => this.Primera(i), 0, i > 1), "-", this.I("Quitar", "", () => this.Quita(i))], 240)

    ; ── Partes comunes ─────────────────────────────────────────────────
    static Vacio(ic, t, s, x, y, w, h, botones := 0) {
        P := Tema.P, cy := y + Max(40, (h - 220) / 2)
        Gfx.Caja(x + w / 2 - 44, cy, 88, 88, 44, P.num), Gfx.Icono(ic, x + w / 2 - 22, cy + 22, 44, P.acento, 2)
        Gfx.Texto(t, x + 20, cy + 104, w - 40, 32, 19, P.texto, 1, "s", true)
        Gfx.Texto(s, x + 30, cy + 138, w - 60, 22, 13, P.texto3, 1, "n", true)
        if botones {
            an := 0
            for b in botones
                an += Gfx.Mide(b[1], 13.5) + 64 + (A_Index > 1 ? 10 : 0)
            bx := x + (w - an) / 2
            for b in botones
                bw := Gfx.Mide(b[1], 13.5) + 64, this.BTexto("v.b" A_Index, bx, cy + 176, bw, 38, b[1], b[2], A_Index = 1, b[3]), bx += bw + 10
        }
    }
    static Tarjeta(x, y, w, h) {
        P := Tema.P
        Gfx.Caja(x, y, w, h, 9, P.fun), Gfx.Borde(x, y, w, h, 9, P.borde)
    }
    static Cabecera(c, d, x, y, w) {                        ; nombre de la ciudad y cuándo se actualizó
        P := Tema.P, xi := x + 28
        Gfx.TextoC(c.nom, xi, y + 14, w - 56, 38, 24, P.texto, 0, "s", true)
        s := Trim((c.region != "" && c.region != c.nom ? c.region ", " : "") c.pais, ", ")
        k := this.Clave(c), est := this.pidiendo.Has(k) ? Tr("Actualizando…") : !d ? "" : Format(Tr("Actualizado a las {}"), FormatTime(d.cuando, "HH:mm"))
        Gfx.TextoC(Trim((s != "" ? s "  ·  " : "") est, " ·"), xi, y + 50, w - 56, 20, 13, P.texto3, 0, "n", true)
        return y + 82
    }
    static HoraT(t) => SubStr(t, 12, 5)
    static DiaT(t, corto := false) {                        ; «Hoy», «Mañana», «Martes 30»
        static es := ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"], en := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        s := StrReplace(SubStr(t, 1, 10), "-"), d := this.datos.Get(this.Clave(this.Ciudad()), 0), hoy := d ? StrReplace(SubStr(this.Ahi(d), 1, 10), "-") : FormatTime(, "yyyyMMdd")
        if (s = hoy)
            return Tr("Hoy")
        if (s = FormatTime(DateAdd(hoy, 1, "Days"), "yyyyMMdd"))
            return Tr("Mañana")
        n := (Lengua.lang = "en" ? en : es)[FormatTime(s, "WDay")]
        return (corto ? SubStr(n, 1, 3) : n) " " Integer(SubStr(s, 7, 2))
    }

    ; ── Pronóstico ─────────────────────────────────────────────────────
    static VHoy(x, y, w, h) {
        P := Tema.P, c := this.Ciudad()
        if !c
            return this.Vacio("pin", "Elegí tu ciudad", "Buscala por el nombre o usá la ubicación de Windows.", x, y, w, h, [["Buscar ciudad", this.SecFn("ciudades"), "lupa"], ["Usar mi ubicación", () => this.Ubicame(), "pin"]])
        d := this.datos.Get(this.Clave(c), 0)
        if !d
            return this.Vacio("sol", this.pidiendo.Has(this.Clave(c)) ? "Trayendo el pronóstico…" : "Todavía no hay datos", this.sinRed != "" ? Tr(this.sinRed) : "Open-Meteo responde en unos segundos.", x, y, w, h, this.pidiendo.Has(this.Clave(c)) ? 0 : [["Reintentar", () => this.Trae(c), "actualizar"]])
        if (this.dia > d.dias.Length)
            this.dia := 0
        if this.dia
            return this.VDia(c, d, x, y, w, h)
        yy := this.AbreZona("main", x, y, w - 2, h), xi := x + 28, cw := w - 56
        yy := this.Cabecera(c, d, x, yy, w)
        if (this.sinRed != "")
            Gfx.Caja(xi, yy - 6, cw, 30, 6, P.peligro & 0xFFFFFF | 0x30000000), Gfx.Texto(this.sinRed, xi + 12, yy - 6, cw - 24, 30, 12.5, P.texto, 0, "n", true), yy += 34
        ; ahora
        hoy := d.dias.Length ? d.dias[1] : 0, ah := 150
        this.Tarjeta(xi, yy, cw, ah)
        Cielo.Dibuja(d.cur.cod, d.cur.dia, xi + 18, yy + 15, 120)
        tx := xi + 150
        Gfx.TextoC(this.TempV(c, d), tx, yy + 8, 220, 84, 56, P.texto, 0, "d")
        Gfx.TextoC(Tr(Cielo.Nombre(d.cur.cod)), tx + 4, yy + 88, cw - 170, 26, 16, P.texto, 0, "s", true)
        Gfx.TextoC(Format(Tr("Sensación térmica {}"), this.TempT(d.cur.sens)) (hoy ? "  ·  " Tr("Máx.") " " this.TempT(hoy.max) "  " Tr("Mín.") " " this.TempT(hoy.min) : ""), tx + 4, yy + 114, cw - 170, 22, 13, P.texto2, 0, "n", true)
        yy += ah + 14
        ; detalles
        hi := this.Desde(d), hh := d.horas.Length >= hi ? d.horas[hi] : 0
        L := [["viento", "Viento", this.VientoT(d.cur.viento) " " this.Rumbo(d.cur.rumbo), d.cur.rafaga != "" ? Format(Tr("Ráfagas de {}"), this.VientoT(d.cur.rafaga)) : ""]
            , ["gota", "Humedad", this.Rd(d.cur.hum) " %", Format(Tr("Presión {} hPa"), this.Rd(d.cur.presion))]
            , ["paraguas", "Lluvia hoy", hoy && hoy.prob != "" ? hoy.prob " %" : "–", hoy && hoy.mm != "" ? this.LluviaT(hoy.mm) : ""]
            , ["sol", "Índice UV", hoy && hoy.uv != "" ? Round(hoy.uv) : "–", hoy && hoy.uv != "" ? Tr(this.UvT(hoy.uv)) : ""]
            , ["nube", "Nubes", this.Rd(d.cur.nubes) " %", hh && hh.vis != "" ? Format(Tr("Visibilidad {} km"), Round(hh.vis / 1000)) : ""]
            , ["amanece", "Sol", hoy ? this.HoraT(hoy.sale) : "–", hoy ? Format(Tr("Se pone a las {}"), this.HoraT(hoy.pone)) : ""]]
        n := cw >= 1100 ? 6 : cw >= 540 ? 3 : 2, tw := (cw - (n - 1) * 10) / n, th := 88
        for i, q in L {
            tx := xi + Mod(i - 1, n) * (tw + 10), ty := yy + ((i - 1) // n) * (th + 10)
            this.Tarjeta(tx, ty, tw, th)
            Gfx.Icono(q[1], tx + 14, ty + 14, 16, P.texto3, 1.4), Gfx.Texto(q[2], tx + 38, ty + 9, tw - 50, 24, 12.5, P.texto3, 0, "n", true)
            Gfx.TextoC(q[3], tx + 14, ty + 34, tw - 28, 30, 19, P.texto, 0, "s", true)
            if (q[4] != "")
                Gfx.TextoC(q[4], tx + 14, ty + 62, tw - 28, 20, 12, P.texto2, 0, "n", true)
        }
        yy += Ceil(L.Length / n) * (th + 10) + 6
        ; por hora: las próximas 24
        Hs := []
        loop 25
            if (hi + A_Index - 1 <= d.horas.Length)
                Hs.Push(d.horas[hi + A_Index - 1])
        yy := this.CabGrafico("Próximas 24 horas", xi, yy, cw)
        this.Tarjeta(xi, yy, cw, 222), this.Grafico(Hs, this.tipoG, xi + 12, yy + 10, cw - 24, true), yy += 236
        ; por día
        Gfx.Texto("Próximos días", xi, yy, cw, 26, 15, P.texto, 0, "s")
        Gfx.Texto("Tocá un día para ver el detalle", xi + 140, yy + 2, cw - 140, 24, 12.5, P.texto3, 2, "n", true), yy += 34
        mn := 999, mx := -999
        for q in d.dias
            mn := Min(mn, q.min = "" ? 999 : q.min), mx := Max(mx, q.max = "" ? -999 : q.max)
        this.Tarjeta(xi, yy, cw, d.dias.Length * 52 + 8), ry := yy + 4
        for i, q in d.dias {
            this.Fondo("dd" i, xi + 4, ry + 3, cw - 8, 46, 6), this.Hit("dd" i, xi + 4, ry + 3, cw - 8, 46, this.DiaFn(i))
            Gfx.TextoC(this.DiaT(q.t), xi + 18, ry, 150, 52, 14, P.texto, 0, i = 1 ? "s" : "n", true)
            Cielo.Dibuja(q.cod, 1, xi + 170, ry + 8, 36)
            Gfx.TextoC(q.prob != "" && q.prob >= 10 ? q.prob " %" : "", xi + 210, ry, 54, 52, 12.5, 0xFF4AA3FF, 0, "s")
            bx := xi + 330, bw := cw - 330 - 70
            if (bw > 60) {
                Gfx.TextoC(this.TempT(q.min), bx - 54, ry, 46, 52, 14, P.texto2, 2)
                Gfx.Caja(bx, ry + 24, bw, 5, 2.5, P.texto3 & 0xFFFFFF | 0x40000000)
                a := (q.min - mn) / Max(1, mx - mn) * bw, b := (q.max - mn) / Max(1, mx - mn) * bw
                Gfx.Degrade(bx + a, ry + 24, Max(5, b - a), 5, 2.5, this.ColorT(q.min), this.ColorT(q.max), 0)
                Gfx.TextoC(this.TempT(q.max), bx + bw + 10, ry, 50, 52, 14, P.texto, 0, "s")
            } else
                Gfx.TextoC(this.TempT(q.max) "  " this.TempT(q.min), xi + 270, ry, cw - 290, 52, 14, P.texto, 2)
            if (i < d.dias.Length)
                Gfx.Caja(xi + 14, ry + 51, cw - 28, 1, 0, P.borde)
            ry += 52
        }
        yy := ry + 18
        Gfx.Texto("Datos del tiempo: Open-Meteo.com (CC BY 4.0)", xi, yy, cw, 20, 11.5, P.texto3), yy += 30
        this.CierraZona("main", yy)
    }
    static DiaFn(i) => () => this.VeDia(i)
    static VeDia(i) {
        d := this.datos.Get(this.Clave(this.Ciudad()), 0)
        if (!d || i < 0 || i > d.dias.Length)
            return
        this.dia := i, this.scr["main"] := 0, this.Refresca()
    }
    static FechaT(t) {                                      ; «31 de diciembre»
        static es := ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
        static en := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        m := Integer(SubStr(t, 6, 2)), n := Integer(SubStr(t, 9, 2))
        return Lengua.lang = "en" ? en[m] " " n : n " de " es[m]
    }
    static HorasT(s) {                                      ; segundos → «9,5 h»
        if (s = "")
            return "–"
        v := Round(s / 3600, 1), v := v = Floor(v) ? Integer(v) : v
        return (Lengua.lang = "en" ? v : StrReplace(v "", ".", ",")) " h"
    }
    ; ── Un día en detalle ──────────────────────────────────────────────
    static VDia(c, d, x, y, w, h) {
        P := Tema.P, i := this.dia, q := d.dias[i]
        yy := this.AbreZona("main", x, y, w - 2, h), xi := x + 28, cw := w - 56
        this.BTexto("d.vuelve", xi, yy + 16, Gfx.Mide("Volver", 13.5) + 62, 34, "Volver", () => this.VeDia(0), false, "atras")
        b2 := Gfx.Mide("Día siguiente", 13.5) + 36, b1 := Gfx.Mide("Día anterior", 13.5) + 36
        this.BTexto("d.sig", xi + cw - b2, yy + 16, b2, 34, "Día siguiente", () => this.VeDia(i + 1), false, "", i < d.dias.Length)
        this.BTexto("d.ant", xi + cw - b2 - b1 - 8, yy + 16, b1, 34, "Día anterior", () => this.VeDia(i - 1), false, "", i > 1)
        yy += 62
        Gfx.TextoC(this.DiaT(q.t), xi, yy, cw, 38, 24, P.texto, 0, "s", true)
        Gfx.TextoC(this.FechaT(q.t) "  ·  " c.nom, xi, yy + 36, cw, 20, 13, P.texto3, 0, "n", true)
        yy += 70
        ; resumen
        this.Tarjeta(xi, yy, cw, 150), Cielo.Dibuja(q.cod, 1, xi + 18, yy + 15, 120), tx := xi + 150
        Gfx.TextoC(this.TempT(q.max), tx, yy + 8, 160, 84, 56, P.texto, 0, "d")
        Gfx.TextoC("/ " this.TempT(q.min), tx + Gfx.MideC(this.TempT(q.max), 56, "d") + 14, yy + 34, 120, 50, 26, P.texto2, 0, "d")
        Gfx.TextoC(Tr(Cielo.Nombre(q.cod)), tx + 4, yy + 88, cw - 170, 26, 16, P.texto, 0, "s", true)
        if (q.smax != "")
            Gfx.TextoC(Format(Tr("Sensación térmica entre {} y {}"), this.TempT(q.smin), this.TempT(q.smax)), tx + 4, yy + 114, cw - 170, 22, 13, P.texto2, 0, "n", true)
        yy += 164
        ; las horas de ese día
        Hs := [], dia := SubStr(q.t, 1, 10), hum := 0, pre := 0, nh := 0, np := 0
        for hh in d.horas
            if (SubStr(hh.t, 1, 10) = dia) {
                Hs.Push(hh)
                if (hh.hum != "")
                    hum += hh.hum, nh++
                if (hh.presion != "")
                    pre += hh.presion, np++
            }
        L := [["paraguas", "Lluvia", q.prob != "" ? q.prob " %" : "–", q.mm != "" ? this.LluviaT(q.mm) (q.hlluvia != "" && q.hlluvia > 0 ? "  ·  " Format(Tr("en {} h"), Round(q.hlluvia)) : "") : ""]
            , ["viento", "Viento", this.VientoT(q.viento) (q.rumbo != "" ? " " this.Rumbo(q.rumbo) : ""), q.rafaga != "" ? Format(Tr("Ráfagas de {}"), this.VientoT(q.rafaga)) : ""]
            , ["sol", "Índice UV", q.uv != "" ? Round(q.uv) : "–", q.uv != "" ? Tr(this.UvT(q.uv)) : ""]
            , ["amanece", "Sol", q.sale != "" ? this.HoraT(q.sale) : "–", q.pone != "" ? Format(Tr("Se pone a las {}"), this.HoraT(q.pone)) : ""]
            , ["nube", "Horas de sol", this.HorasT(q.sol), q.luz != "" ? Format(Tr("de {} de luz"), this.HorasT(q.luz)) : ""]
            , ["gota", "Humedad", nh ? Round(hum / nh) " %" : "–", np ? Format(Tr("Presión {} hPa"), Round(pre / np)) : ""]]
        n := cw >= 1100 ? 6 : cw >= 540 ? 3 : 2, tw := (cw - (n - 1) * 10) / n, th := 88
        for k, e in L {
            tx := xi + Mod(k - 1, n) * (tw + 10), ty := yy + ((k - 1) // n) * (th + 10)
            this.Tarjeta(tx, ty, tw, th)
            Gfx.Icono(e[1], tx + 14, ty + 14, 16, P.texto3, 1.4), Gfx.Texto(e[2], tx + 38, ty + 9, tw - 50, 24, 12.5, P.texto3, 0, "n", true)
            Gfx.TextoC(e[3], tx + 14, ty + 34, tw - 28, 30, 19, P.texto, 0, "s", true)
            if (e[4] != "")
                Gfx.TextoC(e[4], tx + 14, ty + 62, tw - 28, 20, 12, P.texto2, 0, "n", true)
        }
        yy += Ceil(L.Length / n) * (th + 10) + 6
        yy := this.CabGrafico("Hora por hora", xi, yy, cw)
        this.Tarjeta(xi, yy, cw, 222)
        if (Hs.Length >= 2)
            this.Grafico(Hs, this.tipoG, xi + 12, yy + 10, cw - 24, false)
        else
            Gfx.Texto("No hay datos por hora para este día", xi, yy, cw, 222, 13, P.texto3, 1)
        yy += 240
        Gfx.Texto("Datos del tiempo: Open-Meteo.com (CC BY 4.0)", xi, yy, cw, 20, 11.5, P.texto3), yy += 30
        this.CierraZona("main", yy)
    }
    ; ── Gráficos por hora ──────────────────────────────────────────────
    static graficos := [["temp", "Temperatura"], ["lluvia", "Lluvia"], ["viento", "Viento"], ["hum", "Humedad"], ["presion", "Presión"]]
    static CabGrafico(t, xi, yy, cw) {                      ; título y, a la derecha, los botones para elegir qué se ve
        P := Tema.P, an := 0
        for g in this.graficos
            an += Gfx.Mide(g[2], 12.5) + 28 + (A_Index > 1 ? 6 : 0)
        Gfx.Texto(t, xi, yy, cw, 26, 15, P.texto, 0, "s")
        abajo := an > cw - Gfx.Mide(t, 15, "s") - 24, bx := abajo ? xi : xi + cw - an, by := abajo ? yy + 32 : yy - 3
        for g in this.graficos {
            bw := Gfx.Mide(g[2], 12.5) + 28, on := this.tipoG = g[1], id := "g." g[1]
            this.Fondo(id, bx, by, bw, 30, 15, on ? P.sel : P.num), Gfx.Borde(bx, by, bw, 30, 15, on ? P.acento : P.borde)
            Gfx.Texto(g[2], bx, by - 1, bw, 30, 12.5, on ? P.texto : P.texto2, 1, on ? "s" : "n")
            this.Hit(id, bx, by, bw, 30, this.GraficoFn(g[1])), bx += bw + 6
        }
        return yy + (abajo ? 72 : 36)
    }
    static GraficoFn(k) => () => (this.tipoG := k, this.Refresca())
    static Flecha(cx, cy, r, g, c) {                        ; hacia dónde sopla el viento (g: de dónde viene)
        a := (g + 180) * 0.0174533, P := (ang, rr) => [cx + rr * Sin(ang), cy - rr * Cos(ang)]
        p1 := P(a, r), p2 := P(a + 2.45, r), p3 := P(a + 3.14159, r * 0.35), p4 := P(a - 2.45, r)
        Gfx.Poli([p1[1], p1[2], p2[1], p2[2], p3[1], p3[2], p4[1], p4[2]], c)
    }
    static Serie(Hs, f, mn, mx, x, cy0, ch, paso) {         ; los puntos de una curva (si falta un dato, sigue con el anterior)
        pts := [], v := ""
        for i, q in Hs {
            v := q.%f% != "" ? q.%f% : v != "" ? v : mn
            pts.Push(x + (i - 1) * paso, cy0 + ch - (v - mn) / Max(0.001, mx - mn) * ch)
        }
        return pts
    }
    static Grafico(Hs, tipo, x, y, w, ahora) {              ; alto: 200
        P := Tema.P, azul := 0xFF4AA3FF
        if (Hs.Length < 2)
            return
        paso := w / (Hs.Length - 1), cada := w < 600 ? 4 : w < 900 ? 3 : 2
        this.gx0 := x - 8, this.gx1 := x + w + 8
        Et := (i, q) => i = 1 && ahora ? Tr("Ahora") : this.HoraT(q.t)
        Ley := (L) => this.Leyenda(L, x, y + 180, w)
        if (tipo = "lluvia") {
            mxm := 2, base := y + 140, bw := Max(3, Min(18, paso * 0.6))
            for q in Hs
                mxm := Max(mxm, q.mm = "" ? 0 : q.mm)
            for i, q in Hs {
                px := x + (i - 1) * paso
                if (q.prob != "" && q.prob > 0)
                    Gfx.Caja(px - bw / 2, base - q.prob / 100 * 88, bw, q.prob / 100 * 88, 2, azul & 0xFFFFFF | 0x5C000000)
                if (q.mm != "" && q.mm > 0)
                    Gfx.Caja(px - bw / 2, base - Max(2, q.mm / mxm * 88), bw, Max(2, q.mm / mxm * 88), 2, azul)
                if (Mod(i - 1, cada) = 0) {
                    this.Rot(q.prob != "" && q.prob > 0 ? q.prob " %" : "", px, y + 8, 18, 11.5, azul, "s")
                    this.Rot(q.mm != "" && q.mm >= 0.1 ? this.LluviaT(q.mm) : "", px, y + 26, 16, 10.5, P.texto2)
                    this.Rot(Et(i, q), px, y + 150, 20, 12, P.texto2)
                }
            }
            Gfx.Caja(x - 6, base, w + 12, 1, 0, P.borde)
            return Ley([[azul & 0xFFFFFF | 0x5C000000, "Probabilidad"], [azul, "Milímetros"]])
        }
        if (tipo = "viento") {
            mx := 10
            for q in Hs
                mx := Max(mx, q.viento = "" ? 0 : q.viento, q.rafaga = "" ? 0 : q.rafaga)
            cy0 := y + 34, ch := 66, pts := this.Serie(Hs, "viento", 0, mx, x, cy0, ch, paso), raf := this.Serie(Hs, "rafaga", 0, mx, x, cy0, ch, paso)
            rel := [], rel.Push(pts*), rel.Push(x + w, cy0 + ch + 10, x, cy0 + ch + 10)
            Gfx.Poli(rel, P.acento & 0xFFFFFF | 0x22000000), Gfx.Curva(raf, P.texto3, 1.4), Gfx.Curva(pts, P.acento, 2.2)
            for i, q in Hs {
                if (Mod(i - 1, cada) != 0)
                    continue
                px := x + (i - 1) * paso
                Gfx.Punto(px, pts[i * 2], 3.2, P.acento)
                this.Rot(q.viento != "" ? Round(this.VientoN(q.viento)) : "", px, pts[i * 2] - 26, 22, 13, P.texto, "s")
                if (q.rumbo != "")
                    this.Flecha(px, y + 128, 9, q.rumbo, P.texto2)
                this.Rot(Et(i, q), px, y + 150, 20, 12, P.texto2)
            }
            return Ley([[P.acento, Format(Tr("Viento ({})"), this.VientoU())], [P.texto3, "Ráfagas"], [0, "La flecha muestra hacia dónde sopla"]])
        }
        if (tipo = "hum" || tipo = "presion") {
            f := tipo = "hum" ? "hum" : "presion", mn := 1e9, mx := -1e9
            for q in Hs
                if (q.%f% != "")
                    mn := Min(mn, q.%f%), mx := Max(mx, q.%f%)
            if (mx < mn)
                return Gfx.Texto("Sin datos", x, y, w, 170, 13, P.texto3, 1)
            if (tipo = "hum")
                mn := 0, mx := 100
            else
                mn -= 1, mx += 1
            cy0 := y + 44, ch := 70, pts := this.Serie(Hs, f, mn, mx, x, cy0, ch, paso), col := tipo = "hum" ? azul : P.acento
            rel := [], rel.Push(pts*), rel.Push(x + w, cy0 + ch + 14, x, cy0 + ch + 14)
            Gfx.Poli(rel, col & 0xFFFFFF | 0x22000000), Gfx.Curva(pts, col, 2.2)
            for i, q in Hs {
                if (Mod(i - 1, cada) != 0)
                    continue
                px := x + (i - 1) * paso
                Gfx.Punto(px, pts[i * 2], 3.2, col)
                this.Rot(q.%f% != "" ? Round(q.%f%) (tipo = "hum" ? " %" : "") : "", px, pts[i * 2] - 28, 22, 13, P.texto, "s")
                this.Rot(Et(i, q), px, y + 150, 20, 12, P.texto2)
            }
            return Ley([[col, tipo = "hum" ? "Humedad relativa" : "Presión a nivel del mar (hPa)"]])
        }
        ; temperatura
        mn := 999, mx := -999
        for q in Hs
            if (q.temp != "")
                mn := Min(mn, q.temp), mx := Max(mx, q.temp)
        cy0 := y + 52, ch := 52, pts := this.Serie(Hs, "temp", mn, mx, x, cy0, ch, paso)
        rel := [], rel.Push(pts*), rel.Push(x + w, cy0 + ch + 14, x, cy0 + ch + 14)
        Gfx.Poli(rel, P.acento & 0xFFFFFF | 0x22000000), Gfx.Curva(pts, P.acento, 2.2)
        for i, q in Hs {
            if (Mod(i - 1, cada) != 0)
                continue
            px := x + (i - 1) * paso
            Gfx.Punto(px, pts[i * 2], 3.2, P.acento)
            this.Rot(this.TempT(q.temp), px, pts[i * 2] - 28, 22, 13, P.texto, "s")
            Cielo.Dibuja(q.cod, q.dia, Max(this.gx0, Min(px - 17, this.gx1 - 34)), y + 118, 34)
            this.Rot(Et(i, q), px, y + 150, 20, 12, P.texto2)
            if (q.prob != "" && q.prob >= 10)
                this.Rot(q.prob " %", px, y + 104, 18, 11, azul, "s")
        }
        Ley([[P.acento, "Temperatura"], [azul, "Probabilidad de lluvia"]])
    }
    static gx0 := 0, gx1 := 0
    static Rot(t, px, y, h, tam, c, f := "n") {             ; un rótulo centrado en px, sin salirse de la tarjeta
        if (t = "")
            return
        tw := Gfx.MideC(t, tam, f) + 2, lx := Max(this.gx0, Min(px - tw / 2, this.gx1 - tw))
        Gfx.TextoC(t, lx, y, tw + 2, h, tam, c, 0, f)
    }
    static Leyenda(L, x, y, w) {                            ; [[color, texto], …]; color 0: solo texto
        P := Tema.P, an := 0
        for e in L
            an += Gfx.Mide(e[2], 11.5) + (e[1] ? 18 : 0) + (A_Index > 1 ? 18 : 0)
        lx := x + Max(0, (w - an) / 2)
        for e in L {
            if e[1]
                Gfx.Caja(lx, y + 7, 10, 10, 2.5, e[1]), lx += 16
            Gfx.Texto(e[2], lx, y, Gfx.Mide(e[2], 11.5) + 4, 24, 11.5, P.texto3), lx += Gfx.Mide(e[2], 11.5) + 18
        }
    }
    static Rd(v) => v = "" ? "–" : Round(v)                ; un dato que no llegó no rompe la pantalla
    static UvT(u) => u < 3 ? "Bajo" : u < 6 ? "Moderado" : u < 8 ? "Alto" : u < 11 ? "Muy alto" : "Extremo"
    static ColorT(t) {                                      ; azul el frío, naranja el calor
        static L := [[-5, 0x5B8DEF], [8, 0x4FB3E8], [16, 0x6CCB8F], [24, 0xF2C14E], [32, 0xF08A3C], [40, 0xE5484D]]
        if (t <= L[1][1])
            return 0xFF000000 | L[1][2]
        loop L.Length - 1
            if (t <= L[A_Index + 1][1]) {
                f := (t - L[A_Index][1]) / (L[A_Index + 1][1] - L[A_Index][1]), a := L[A_Index][2], b := L[A_Index + 1][2]
                return 0xFF000000 | Round(((a >> 16) & 255) * (1 - f) + ((b >> 16) & 255) * f) << 16 | Round(((a >> 8) & 255) * (1 - f) + ((b >> 8) & 255) * f) << 8 | Round((a & 255) * (1 - f) + (b & 255) * f)
            }
        return 0xFF000000 | L[-1][2]
    }
    static Horas(d, i0, x, y, w, h) {                       ; curva de temperatura, íconos y probabilidad de lluvia
        P := Tema.P, Hs := []
        loop 25
            if (i0 + A_Index - 1 <= d.horas.Length)
                Hs.Push(d.horas[i0 + A_Index - 1])
        if (Hs.Length < 2)
            return
        mn := 999, mx := -999
        for q in Hs
            mn := Min(mn, q.temp), mx := Max(mx, q.temp)
        paso := w / (Hs.Length - 1), cy0 := y + 52, ch := 52, pts := [], cada := w < 600 ? 4 : w < 900 ? 3 : 2
        for i, q in Hs
            pts.Push(x + (i - 1) * paso, cy0 + ch - (q.temp - mn) / Max(1, mx - mn) * ch)
        rel := [], rel.Push(pts*), rel.Push(x + w, cy0 + ch + 14, x, cy0 + ch + 14)
        Gfx.Poli(rel, P.acento & 0xFFFFFF | 0x22000000), Gfx.Curva(pts, P.acento, 2.2)
        for i, q in Hs {
            px := x + (i - 1) * paso
            if (Mod(i - 1, cada) != 0)
                continue
            Gfx.Punto(px, pts[i * 2], 3.2, P.acento)
            Gfx.TextoC(this.TempT(q.temp), px - 26, pts[i * 2] - 28, 52, 22, 13, P.texto, 1, "s")
            Cielo.Dibuja(q.cod, q.dia, px - 17, y + 118, 34)
            Gfx.TextoC(i = 1 ? Tr("Ahora") : this.HoraT(q.t), px - 30, y + 150, 60, 20, 12, P.texto2, 1)
            if (q.prob != "" && q.prob >= 10)
                Gfx.TextoC(q.prob " %", px - 26, y + 104, 52, 18, 11, 0xFF4AA3FF, 1, "s")
        }
    }

    ; ── Calidad del aire ───────────────────────────────────────────────
    static VAire(x, y, w, h) {
        P := Tema.P, c := this.Ciudad()
        if !c
            return this.Vacio("pin", "Elegí tu ciudad", "Buscala por el nombre o usá la ubicación de Windows.", x, y, w, h, [["Buscar ciudad", this.SecFn("ciudades"), "lupa"]])
        d := this.datos.Get(this.Clave(c), 0)
        if (!d || !d.aire || d.aire.eu = "")
            return this.Vacio("hoja", "Sin datos de calidad del aire", "Open-Meteo no tiene datos para este lugar en este momento.", x, y, w, h)
        a := d.aire, yy := this.AbreZona("main", x, y, w - 2, h), xi := x + 28, cw := w - 56
        yy := this.Cabecera(c, d, x, yy, w)
        q := this.Aqi(a.eu)
        this.Tarjeta(xi, yy, cw, 140)
        Gfx.Punto(xi + 70, yy + 70, 46, 0xFF000000 | q[2]), Gfx.TextoC(this.Rd(a.eu), xi + 24, yy + 46, 92, 48, 30, 0xFF101010, 1, "s")
        Gfx.Texto(q[1], xi + 140, yy + 30, cw - 160, 34, 22, P.texto, 0, "s", true)
        Gfx.Texto(q[3], xi + 140, yy + 66, cw - 160, 22, 13, P.texto2, 0, "n", true)
        Gfx.TextoC(Format(Tr("Índice europeo (0 a 100+)  ·  Índice de EE. UU.: {}"), this.Rd(a.us)), xi + 140, yy + 92, cw - 160, 20, 12, P.texto3, 0, "n", true)
        yy += 154
        Gfx.Texto("Contaminantes", xi, yy, cw, 26, 15, P.texto, 0, "s"), yy += 34
        L := [["PM2.5", a.pm25, "µg/m³", "Partículas finas"], ["PM10", a.pm10, "µg/m³", "Partículas"], ["O₃", a.o3, "µg/m³", "Ozono"], ["NO₂", a.no2, "µg/m³", "Dióxido de nitrógeno"], ["SO₂", a.so2, "µg/m³", "Dióxido de azufre"], ["CO", a.co, "µg/m³", "Monóxido de carbono"]]
        n := Max(2, Min(3, Floor((cw + 10) / 220))), tw := (cw - (n - 1) * 10) / n, th := 84
        for i, q in L {
            tx := xi + Mod(i - 1, n) * (tw + 10), ty := yy + ((i - 1) // n) * (th + 10)
            this.Tarjeta(tx, ty, tw, th)
            Gfx.TextoC(q[1], tx + 14, ty + 8, tw - 28, 24, 14, P.texto, 0, "s"), Gfx.Texto(q[4], tx + 14, ty + 30, tw - 28, 20, 12, P.texto3, 0, "n", true)
            Gfx.TextoC((q[2] = "" ? "–" : Round(q[2], q[2] < 10 ? 1 : 0)) " " q[3], tx + 14, ty + 50, tw - 28, 26, 16, P.texto, 0, "n", true)
        }
        yy += Ceil(L.Length / n) * (th + 10) + 6
        Gfx.Texto("Polen", xi, yy, cw, 26, 15, P.texto, 0, "s"), yy += 34
        nom := Map("alder", "Aliso", "birch", "Abedul", "grass", "Pastos", "mugwort", "Artemisa", "olive", "Olivo", "ragweed", "Ambrosía"), tipos := []
        for k in ["grass", "birch", "alder", "olive", "mugwort", "ragweed"]
            if (a.polen.Has(k) || a.polenH.Has(k))
                tipos.Push(k)
        if !tipos.Length {
            this.Tarjeta(xi, yy, cw, 62), Gfx.Icono("hoja", xi + 16, yy + 21, 20, P.texto3, 1.5)
            Gfx.Texto("No hay datos de polen para este lugar. Open-Meteo solo los tiene para Europa.", xi + 48, yy, cw - 64, 62, 13, P.texto2, 0, "n", true)
            yy += 76
        } else {
            a0 := SubStr(this.Ahi(d), 1, 10), th2 := 120
            for i, k in tipos {
                tx := xi + Mod(i - 1, n) * (tw + 10), ty := yy + ((i - 1) // n) * (th2 + 10), L := a.polenH.Get(k, []), v := a.polen.Get(k, "")
                dias := Map(), orden := []                  ; lo más alto de cada día
                for e in L {
                    f := SubStr(e.t, 1, 10)
                    if (StrCompare(f, a0) < 0)
                        continue
                    if !dias.Has(f)
                        dias[f] := e.v, orden.Push(f)
                    else
                        dias[f] := Max(dias[f], e.v)
                }
                if (v = "" && orden.Length)
                    v := dias[orden[1]]
                this.Tarjeta(tx, ty, tw, th2), Gfx.Texto(nom[k], tx + 14, ty + 8, tw - 28, 24, 14, P.texto, 0, "s")
                if (v != "") {
                    nv := this.PolenN(v)
                    Gfx.TextoC(Round(v) " " Tr("granos/m³"), tx + 14, ty + 32, tw - 28, 24, 15, P.texto, 0, "n", true)
                    Gfx.Texto(nv[1], tx + 14, ty + 8, tw - 28, 24, 12.5, 0xFF000000 | nv[2], 2, "s")
                }
                nd := Min(4, orden.Length)
                if nd {
                    cw2 := (tw - 28 - (nd - 1) * 6) / nd
                    for o in orden {
                        if (A_Index > nd)
                            break
                        bx := tx + 14 + (A_Index - 1) * (cw2 + 6)
                        Gfx.Caja(bx, ty + 70, cw2, 8, 4, 0xFF000000 | this.PolenN(dias[o])[2])
                        Gfx.TextoC(this.DiaT(o, true), bx - 4, ty + 82, cw2 + 8, 22, 11.5, P.texto3, 1, "n", true)
                    }
                }
            }
            yy += Ceil(tipos.Length / n) * (th2 + 10) + 6
        }
        if a.horas.Length {                                 ; las próximas horas
            Gfx.Texto("Próximas 24 horas", xi, yy, cw, 26, 15, P.texto, 0, "s"), yy += 34
            this.Tarjeta(xi, yy, cw, 120), a0 := SubStr(this.Ahi(d), 1, 13) ":00", L := []
            for q in a.horas
                if (StrCompare(q.t, a0) >= 0 && L.Length < 24 && q.eu != "")
                    L.Push(q)
            if L.Length {
                bw := (cw - 24) / L.Length, mxv := 50
                for q in L
                    mxv := Max(mxv, q.eu)
                for i, q in L {
                    bh := Max(3, q.eu / mxv * 70), bx := xi + 12 + (i - 1) * bw
                    Gfx.Caja(bx + 2, yy + 84 - bh, bw - 4, bh, 3, 0xFF000000 | this.Aqi(q.eu)[2])
                    if (Mod(i - 1, 4) = 0)
                        Gfx.TextoC(i = 1 ? Tr("Ahora") : this.HoraT(q.t), bx - 14, yy + 90, bw + 28, 20, 11.5, P.texto2, 1)
                }
            }
            yy += 134
        }
        Gfx.Texto("Datos: Open-Meteo.com, con CAMS (Copernicus)", xi, yy, cw, 20, 11.5, P.texto3), yy += 30
        this.CierraZona("main", yy)
    }
    static PolenN(v) => v < 10 ? [Tr("Bajo"), 0x50C878] : v < 50 ? [Tr("Moderado"), 0xF2C14E] : v < 200 ? [Tr("Alto"), 0xF08A3C] : [Tr("Muy alto"), 0xE5484D]
    static Aqi(v) {                                         ; índice europeo: nombre, color y consejo
        if (v < 20)
            return [Tr("Buena"), 0x50C878, Tr("El aire está limpio.")]
        if (v < 40)
            return [Tr("Aceptable"), 0x9ACD32, Tr("Está bien para estar afuera.")]
        if (v < 60)
            return [Tr("Moderada"), 0xF2C14E, Tr("Las personas sensibles pueden notar molestias.")]
        if (v < 80)
            return [Tr("Mala"), 0xF08A3C, Tr("Mejor evitar el ejercicio intenso al aire libre.")]
        if (v < 100)
            return [Tr("Muy mala"), 0xE5484D, Tr("Conviene quedarse adentro si es posible.")]
        return [Tr("Pésima"), 0x9B59B6, Tr("Evitá estar afuera.")]
    }

    ; ── Ciudades ───────────────────────────────────────────────────────
    static VCiudades(x, y, w, h) {
        P := Tema.P, yy := this.AbreZona("main", x, y, w - 2, h), xi := x + 28, cw := w - 56
        Gfx.Texto("Ciudades", xi, yy + 14, cw, 40, 24, P.texto, 0, "s")
        Gfx.Texto("La primera es la principal: la del ícono junto a la hora y la de los avisos.", xi, yy + 52, cw, 20, 13, P.texto3, 0, "n", true)
        yy += 86, e := this.eds["ciudad"]
        bw := Min(220, Gfx.Mide("Usar mi ubicación", 13.5) + 60)
        this.Campo("ciudad", xi, yy, cw - bw - 10, 38)
        if (e.t = "" && this.foco != "ciudad")
            Gfx.Icono("lupa", xi + 12, yy + 11, 16, P.texto3, 1.3), Gfx.Texto("Buscar una ciudad, por ejemplo: Córdoba, Argentina", xi + 36, yy, cw - bw - 60, 38, 14, P.texto3, 0, "n", true)
        this.BTexto("c.ubi", xi + cw - bw, yy, bw, 38, "Usar mi ubicación", () => this.Ubicame(), false, "pin")
        yy += 50
        if (this.buscando || this.busq.Length || Trim(e.t) != "") {
            if this.buscando
                Gfx.Texto("Buscando…", xi + 4, yy, cw, 30, 13, P.texto3), yy += 34
            else if (!this.busq.Length && StrLen(Trim(e.t)) >= 2)
                Gfx.Texto("No se encontró ningún lugar con ese nombre", xi + 4, yy, cw, 30, 13, P.texto3), yy += 34
            for i, r in this.busq {
                id := "b" i
                this.Fondo(id, xi, yy, cw, 50, 7, P.fun), Gfx.Borde(xi, yy, cw, 50, 7, P.borde)
                Gfx.Icono("pin", xi + 14, yy + 16, 18, P.texto3, 1.4)
                Gfx.TextoC(r.nom, xi + 44, yy + 5, cw - 60, 22, 14, P.texto, 0, "s", true), Gfx.TextoC(Trim((r.HasOwnProp("zona") && r.zona != "" && r.zona != r.nom ? r.zona ", " : "") r.region ", " r.pais, ", "), xi + 44, yy + 26, cw - 60, 18, 12, P.texto3, 0, "n", true)
                this.Hit(id, xi, yy, cw, 50, this.AgregaFn(r)), yy += 56
            }
            yy += 10
        }
        if !this.ciudades.Length
            Gfx.Texto("Todavía no agregaste ninguna ciudad.", xi + 4, yy + 4, cw, 24, 13.5, P.texto2), yy += 34
        n := Max(1, Min(3, Floor((cw + 12) / 260))), tw := (cw - (n - 1) * 12) / n, th := 112
        for i, c in this.ciudades {
            tx := xi + Mod(i - 1, n) * (tw + 12), ty := yy + ((i - 1) // n) * (th + 12), id := "cc" i, d := this.datos.Get(this.Clave(c), 0)
            this.Fondo(id, tx, ty, tw, th, 9, P.fun), Gfx.Borde(tx, ty, tw, th, 9, i = this.sel ? P.acento : P.borde, i = this.sel ? 1.6 : 1)
            Gfx.TextoC(c.nom, tx + 16, ty + 12, tw - 120, 24, 15, P.texto, 0, "s", true)
            Gfx.TextoC(i = 1 ? Tr("Principal") (c.auto ? "  ·  " Tr("tu ubicación") : "") : c.auto ? Tr("Tu ubicación") : c.pais, tx + 16, ty + 36, tw - 120, 18, 12, i = 1 ? P.acento : P.texto3, 0, "n", true)
            if d {
                Cielo.Dibuja(d.cur.cod, d.cur.dia, tx + tw - 76, ty + 12, 60)
                Gfx.TextoC(this.TempV(c, d), tx + 16, ty + 54, 120, 44, 30, P.texto, 0, "d")
                if d.dias.Length
                    Gfx.TextoC(this.TempT(d.dias[1].max) " / " this.TempT(d.dias[1].min), tx + tw - 140, ty + 76, 124, 22, 12.5, P.texto2, 2)
            } else
                Gfx.Texto(this.pidiendo.Has(this.Clave(c)) ? "Trayendo…" : "Sin datos", tx + 16, ty + 66, 200, 24, 13, P.texto3)
            this.Hit(id, tx, ty, tw, th, this.CiudadFn(i), 0, false, this.MenuCiudadFn(i))
        }
        yy += Ceil(this.ciudades.Length / n) * (th + 12) + 10
        if this.ciudades.Length
            Gfx.Texto("Clic derecho en una ciudad para hacerla la principal o quitarla.", xi, yy, cw, 20, 12, P.texto3), yy += 28
        this.CierraZona("main", yy)
    }
    static AgregaFn(r) => () => this.Agrega(r)
    static VeBusca() {
        this.vista := "edit", this.sec := "ciudades", this.foco := "ciudad", e := this.eds["ciudad"], e.a := 0, e.c := StrLen(e.t), this.parpadeo := true, this.Refresca()
    }
    static Tecla(vk, c, a, s, rep := false) {
        if (this.dlg || this.pop)
            return this.TeclaMenu(vk, c, a, s)
        f := 0
        if (c && !a) {
            switch vk {
                case 0x46: f := () => this.VeBusca()
                case 0xBC: f := () => this.Ajustes()
                case 0x52: f := () => this.Turno(true)
                case 0x57: f := () => this.Cierra()
            }
        } else if (vk = 0x1B) {
            if (this.vista != "edit")
                this.vista := "edit"
            else if (this.dia && this.foco = "")
                this.VeDia(0)
            else if (this.foco = "ciudad")
                this.eds["ciudad"].Pon(""), this.busq := [], this.foco := ""
            this.Refresca()
            return true
        } else if (vk = 0x74)                               ; F5
            f := () => this.Turno(true)
        if f {
            SetTimer(f, -1)
            return true
        }
        if (this.vista != "edit")
            return false
        if (this.foco != "")
            return this.TeclaCampo(vk, c && !a, s)
        if (c || a)
            return false
        switch vk {
            case 0x25, 0x27:
                if !this.dia
                    return false
                this.VeDia(Max(1, this.dia + (vk = 0x25 ? -1 : 1)))
            case 0x26, 0x28:
                if this.ciudades.Length
                    this.sel := Mod(this.sel - 1 + (vk = 0x26 ? -1 : 1) + this.ciudades.Length, this.ciudades.Length) + 1, this.PonIconoT(), this.Refresca()
            default: return false
        }
        return true
    }
    static Suelta1() {
    }
    static TempV(c, d) {                                    ; la temperatura de ahora; si es vieja y se está actualizando, no se muestra (así no salta de 28 a 27)
        return this.pidiendo.Has(this.Clave(c)) && DateDiff(A_Now, d.cuando, "Minutes") >= 10 ? "–°" : this.TempT(d.cur.temp)
    }
    static MuestraBarra() {
    }
    static TomaFoco() {
    }

    ; ── Ajustes ────────────────────────────────────────────────────────
    static modos := ["Sistema", "Oscuro", "Claro"], intensidades := ["Más transparente", "Normal", "Más opaco"], origenes := ["Automático", "Windows", "Fondo de pantalla"], zooms := [90, 100, 110, 125]
    static VAjus(x, y, w, h) {
        P := Tema.P, an := Min(760, w - 40), xi := x + (w - an) / 2, wi := an, cw := Min(200, wi * 0.4)
        yy := this.AbreZona("ajus", x, y, w - 2, h - 2)
        yy := this.Titulo("Ajustes", "Se aplican al instante y quedan guardados.  ·  Versión " this.version, xi, yy) - 4
        F := (t, s, al := 62) => (Gfx.Caja(xi, yy, wi, al, 7, P.fun), Gfx.Borde(xi, yy, wi, al, 7, P.borde), Gfx.Texto(t, xi + 16, yy + 10, wi - cw - 50, 22, 14, P.texto, 0, "n", true), Gfx.Texto(s, xi + 16, yy + 32, wi - cw - 46, 18, 12, P.texto3, 0, "n", true), yy += al + 5, yy - al - 5)
        S := (t) => (Gfx.Texto(t, xi + 2, yy + 6, 300, 24, 13, P.texto2, 0, "s"), yy += 34)
        cx := xi + wi - cw - 14, K := (id, q, L, i, fn) => this.Combo(id, cx, q + 13, cw, 36, L, i, fn)
        V := (id, q, k, fn := 0) => this.Llave(id, xi + wi - 58, q + 20, this.%k%, () => (this.%k% := !this.%k%, fn ? fn.Call() : 0))
        AC := () => (S("Actualizaciones"), q := F(Actualiza.Titulo, Actualiza.Detalle), Actualiza.Boton(cx, q + 13, cw), q := F("Buscar actualizaciones automáticamente", Actualiza.DetCada), this.Combo("asac", cx, q + 13, cw, 36, Actualiza.cadaT, Actualiza.Cual, (i) => Actualiza.PonCada(i)))
        AC()                                                ; siempre primero, así el botón no cambia de lugar
        S("Idioma"), K("aidm", F("Idioma de los menús y botones", "Language · Idioma"), Lengua.nombres, Lengua.lang = "en" ? 2 : 1, ObjBindMethod(this, "PonIdioma"))
        S("Unidades")
        K("aute", F("Temperatura", "Celsius o Fahrenheit"), ["°C", "°F"], this.uTemp = "f" ? 2 : 1, (i) => (this.uTemp := i = 2 ? "f" : "c", this.GuardaCfg(), this.PonIconoT()))
        K("auvi", F("Viento", "Velocidad del viento"), ["km/h", "m/s", "mph", Tr("nudos")], this.Ind(["kmh", "ms", "mph", "kn"], this.uViento), (i) => (this.uViento := ["kmh", "ms", "mph", "kn"][i], this.GuardaCfg()))
        K("aull", F("Lluvia", "Cuánta agua cae"), ["mm", Tr("pulgadas")], this.uLluvia = "in" ? 2 : 1, (i) => (this.uLluvia := i = 2 ? "in" : "mm", this.GuardaCfg()))
        S("Avisos")
        V("aavi", F("Avisar si va a llover", "Mira las próximas 12 horas de la ciudad principal. Ejemplo: «Va a llover hoy a las 17:30»"), "avisos", () => (this.avisos && !this.bandeja ? (this.bandeja := true, this.PonBandeja()) : 0, this.GuardaCfg()))
        V("aban", F("Temperatura junto a la hora", "El ícono muestra los grados. Al cerrar la ventana sigue ahí para los avisos"), "bandeja", () => (this.PonBandeja(), this.PonInicio(), this.GuardaCfg()))
        V("aini", F("Abrir con Windows", "Arranca escondido junto a la hora, para avisarte aunque no lo abras"), "inicio", () => (this.PonInicio(), this.GuardaCfg()))
        S("Pronóstico")
        CA := [15, 30, 60, 120], CT := []
        for cv in CA
            CT.Push(cv < 60 ? Format(Tr("Cada {} minutos"), cv) : cv = 60 ? Tr("Cada 1 hora") : Format(Tr("Cada {} horas"), cv // 60))
        K("acad", F("Actualizar el pronóstico", "Cada cuánto se trae de nuevo"), CT, this.Ind(CA, this.cada, 2), (i) => (this.cada := CA[i], this.GuardaCfg()))
        V("aubi", F("Usar la ubicación de Windows", "La primera vez, para elegir tu ciudad sola. Se manda redondeada a 1 km"), "usarUbic", () => this.GuardaCfg())
        Gfx.Texto("Los datos vienen de Open-Meteo.com (licencia CC BY 4.0). El nombre del lugar de tu ubicación, de OpenStreetMap.", xi + 2, yy + 2, wi, 20, 12, P.texto3, 0, "n", true), yy += 30
        S("Apariencia")
        K("amat", F("Material de la ventana", Tema.material = "Sólido" ? "Tono liso, sin transparencia" : Tema.plano ? (Tema.material = "Acrílico" && Tema.motor = "Automático" && !Tema.SinTransp() ? "Acrílico en gris liso, sin transparencia" : "Tono liso: tu Windows no está mostrando la transparencia") : Tema.falso ? (Papel.Vivo() ? "Vidrio en vivo: se ve lo que hay detrás de la ventana" : "Dibujado por el programa con tu fondo de pantalla") : "Dibujado por Windows"), Tema.materiales, this.Ind(Tema.materiales, Tema.material), ObjBindMethod(this, "PonTema", "material", Tema.materiales))
        K("aton", F("Tono del fondo", "Predeterminado usa el de cada material; Grafito, un gris azulado"), Tema.tonos, this.Ind(Tema.tonos, Tema.tono), ObjBindMethod(this, "PonTema", "tono", Tema.tonos))
        K("amot", F("Origen del efecto", Tema.motor = "Fondo de pantalla" ? "Todos los materiales, menos Sólido, muestran tu fondo desenfocado" : "Automático elige lo mejor para cada material"), this.origenes, this.Ind(this.origenes, Tema.motor), ObjBindMethod(this, "PonMotor"))
        K("aint", F("Transparencia", Tema.opaco ? "Con este material no cambia nada: el fondo es liso" : "Cuánto se ve lo que hay detrás"), this.intensidades, this.Ind(this.intensidades, Tema.intens), ObjBindMethod(this, "PonTema", "intens", this.intensidades))
        if (Tema.material = "HyperGlass" && !Tema.plano) {   ; HyperGlass: los mismos ajustes que rustyfiles
            K("avmo", F("Motor del vidrio", Tema.vidrioWin ? Tema.porque : "Propio: todos los ajustes, quieto al arrastrar"), ["Windows", "Propio"], Tema.vidrioWin ? 1 : 2, (i) => this.PonVidrio("vidrioWin", i = 1))
            if Tema.UsaWindows() {                           ; el desenfoque lo pone Windows: solo se elige el tinte y la capa
                q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                for r in [["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"], ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                    q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                    this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                    Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                }
            } else {
                q := F("Ver lo que hay detrás", !Papel.vivoOk ? "Tu Windows no lo permite: se ve el fondo de pantalla" : Tema.vivo ? "En vivo: íconos y ventanas de atrás" : "Solo el fondo de pantalla. La ventana sale en las capturas")
                this.Llave("avvi", xi + wi - 58, q + 20, Tema.vivo && Papel.vivoOk, () => this.PonVidrio("vivo"))
                if Papel.Vivo() {
                    q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                    for r in [["escarcha", "Escarcha", "Cuánto se desenfoca. En 0 es transparente"]
                        , ["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"]
                        , ["refraccion", "Refracción de bordes", "Cuánto desvían los bordes lo de atrás"], ["saturacion", "Saturación de color", "Qué tan intensos se ven los colores"]
                        , ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                        q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                        this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                        Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                    }
                    q := F("Sin refracción si está maximizada", "Desactiva la refracción de bordes en las ventanas maximizadas"), this.Llave("avrm", xi + wi - 58, q + 20, Tema.refMax, () => this.PonVidrio("refMax"))
                    q := F("Congelar el vidrio cuando no esté al frente", "Guarda la última imagen y gasta menos"), this.Llave("avco", xi + wi - 58, q + 20, Tema.congela, () => this.PonVidrio("congela"))
                }
            }
        }
        K("amod", F("Tema", "Oscuro, claro o el que use Windows"), this.modos, this.Ind(this.modos, Tema.modo), ObjBindMethod(this, "PonTema", "modo", this.modos))
        q := F("Color de acento", Tema.acento = "Sistema" ? "Sistema (el de Windows)" : Tema.acento, 96), px := xi + 6     ; los colores van en una fila abajo del texto
        for n in Tema.ordenCol {
            c := n = "Sistema" ? 0 : 0xFF000000 | Tema.colores[n][P.oscuro ? 1 : 2], id := "ac" n, mx := px + 14
            if c
                Gfx.Punto(mx, q + 70, 9, c)
            else
                Gfx.Aro(mx, q + 70, 8.5, P.texto2, 1.4), Gfx.Texto("A", mx - 9, q + 60, 18, 19, 11, P.texto2, 1, "s")
            if (Tema.acento = n)
                Gfx.Aro(mx, q + 70, 12, P.texto, 1.6)
            else if (this.sobre == id)
                Gfx.Aro(mx, q + 70, 12, P.texto3, 1.2)
            this.Hit(id, px, q + 56, 28, 28, ObjBindMethod(this, "PonAc", n)), px += 28
        }
        K("azoo", F("Tamaño de la interfaz", "Agranda o achica menús y botones"), ["90 %", "100 %", "110 %", "125 %"], this.Ind(this.zooms, this.escala, 2), ObjBindMethod(this, "PonZoom"))
        K("alet", F("Letra de los menús", "Nítido usa el ClearType de Windows cuando el fondo es liso"), ["Nítido", "Suave"], Gfx.letra = "Suave" ? 2 : 1, ObjBindMethod(this, "PonLetra"))
        q := F("Letra más gruesa", "Para leer mejor: el texto normal pasa a semi negrita"), this.Llave("agru", xi + wi - 58, q + 20, this.letraGruesa, () => (this.letraGruesa := !this.letraGruesa, Gfx.grueso := this.letraGruesa, this.GuardaCfg(), this.Refresca()))
        if this.letraGruesa
            K("agro", F("Grosor de la letra", "Probá cuál se lee mejor en tu pantalla"), this.letraPesosT, this.letraPeso, (i) => (this.letraPeso := i, Gfx.peso := i, this.GuardaCfg(), this.Refresca()))
        K("alta", F("Tamaño de la letra", "Solo el texto: los botones quedan iguales"), this.letraTamsT, this.Ind(this.letraTams, this.letraTam, 8), (i) => (this.letraTam := this.letraTams[i], Gfx.letraTam := this.letraTam / 100, this.GuardaCfg(), this.Refresca()))
        q := F("Animaciones", "Al minimizar, maximizar y pasar el mouse"), this.Llave("aani", xi + wi - 58, q + 20, this.animV, () => this.AlternaAnim())
        q := F("Siempre visible", "La ventana queda por encima de las demás"), this.Llave("afij", xi + wi - 58, q + 20, this.fijada, () => this.Siempre())
        Gfx.Texto("Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo.", xi + 2, yy + 8, wi, 22, 12, P.texto3), yy += 44
        this.CierraZona("ajus", yy)
    }
}
; quita medio emoji de las puntas: una expresión regular no acepta caracteres cortados
Sano(s) {
    if (s != "" && (NumGet(StrPtr(s), "ushort") & 0xFC00) = 0xDC00)
        s := SubStr(s, 2)
    if (s != "" && (NumGet(StrPtr(s), (StrLen(s) - 1) * 2, "ushort") & 0xFC00) = 0xD800)
        s := SubStr(s, 1, -1)
    return s
}
