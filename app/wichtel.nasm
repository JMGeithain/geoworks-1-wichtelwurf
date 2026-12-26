; SPDX-License-Identifier: Apache-2.0
; Copyright 2026 Johannes Möller, Syhra
; Wichtelwurf fuer das Ensemble-1.2-Profil / GeoWorks 1.28.
; Sprache: lang.inc ist leer (deutsch) oder enthaelt "%define LANG_EN 1".
;
; Spiel: Wichtel necken ein Bergdorf; der Spieler wirft 90 Sekunden lang
; Schneebaelle. Ein Ball fliegt 6/18 s, man muss also etwas vorhalten.
;
; Aufbau: Alles Sichtbare ausser der Landschaft steht in "slots" (32 Bytes je
; Figur, Reihenfolge = von hinten nach vorn). step rechnet 1/18 s weiter;
; render sucht die Figuren, die sich geaendert haben, setzt ihr Rechteck im
; Speicher neu zusammen (Landschaft, dann alle Figuren darin) und zeichnet es
; mit einem GrDrawBitmap. Deshalb flackert nichts.
;
; Zeit: Der BIOS-Zaehler (18,2 Hz) gibt den Takt, das Spiel laeuft also auf
; jedem Rechner gleich schnell; langsame lassen Bilder aus.
;
; Geruest (Info-Dialog, Hilfe, Menues, Tick-Nachricht) aus Sokoban 1.0.
; Lesefuehrung durch diese Datei:
;   1. Konstanten und das 32-Byte-Format einer Figur (slot).
;   2. Methoden-Tabellen: So findet GEOS die Einsprungpunkte unten.
;   3. Info-Dialog, Menues, Tastatur und Maus (Eingaben aendern nur Zustand).
;   4. tick/step: die Spieluhr und ein Rechenschritt von 1/18,2 Sekunde.
;   5. spawn und die h_*-Behandler: jede Figurenart bewegt sich selbst.
;   6. Trefferpruefung, Punkte, Bonusfiguren und der PC-Lautsprecher.
;   7. Zeichnen: render vergleicht alt/neu, compose setzt ein Teilbild im
;      Speicher zusammen, pack macht daraus eine GEOS-4-Bit-Bitmap.
;   8. Leiste (HUD), Tafel, Bestenliste-Datei, Tabellen und Variablen.
; Die Bilddaten selbst stehen in art.inc/logo.inc (erzeugt, siehe dort) und
; die Berkeley-Zeichenbreiten in berkwidth.inc; hier steht nur die Logik.
; Koordinaten sind, wo nicht anders gesagt, Landschafts-Pixel; Positionen
; in Figuren stehen in 1/16 Pixel, damit langsame Bewegungen weich laufen
; und trotzdem ganzzahlig gerechnet werden kann (kein Gleitkomma).
%include "ensemble12.inc"
%include "lang.inc"
%include "artdef.inc"
%define PROCESS_CLASS 0x40
; sitzt die 36 Pixel hohe Leiste. Ein festes Mass haelt alle Tabellen,
; Verstecke und Bildpositionen einfach; layout skaliert nur 1x oder 2x.
%define FONT_UI  0x0202             ; Berkeley
%define SW   624                    ; Landschaft
%define SH   364
%define HUDH 36                     ; Leiste darunter
%define PX0  152                    ; Tafel (gerade Zahlen)
%define PY0  104
%define PX1  472
%define PY1  324
; kleiner gaebe mehr GrDrawBitmap-Aufrufe. Der Block haelt erst ein Byte
; je Pixel (O_COMP, leicht zu uebermalen) und dahinter die gepackte
; 4-Bit-Bitmap (O_BMP, zwei Pixel je Byte, bei 2x vierfach Flaeche).
; TRANSP ist die Farbnummer, die in Bildlaeufen "durchsichtig" bedeutet.
%define MAXR 96                     ; groesstes Teilbild
%define O_COMP 0                    ; ein Byte je Pixel
%define O_BMP  MAXR*MAXR            ; Bitmap-Kopf und 4-Bit-Zeilen, bis 2fach
%define BLKSIZE O_BMP+6+MAXR*MAXR*2
%define TRANSP 13

; Titel und Ende zeigen die Tafel, Pause friert step ein, Spiel laeuft.
; NBALLS ist der Vorrat, FLYT die Flugdauer in Schritten (Vorhalten!).
; Spielzustand
%define M_TITLE 0
%define M_PLAY  1
%define M_OVER  2
%define M_PAUSE 3
%define ROUND   1638                ; 90 s in 1/18,2 s
%define NBALLS  6
%define FLYT    6                   ; Flugzeit eines Schneeballs

; A_VX/A_VY das Tempo je Schritt, A_T ein frei nutzbarer Zaehler
; (Alter, Animationsphase), A_P/A_Q zwei Merkfelder, deren Bedeutung
; jede Art selbst festlegt (Ziel, Versteck, Bildzahl ...).
; A_SPR/A_MIR/A_MAP beschreiben das jetzige Bild: Nummer, Spiegelung
; und Farbtabelle (Muetzenfarbe). A_CLIP ist die Oberkante eines
; Verstecks: Darunter wird die Figur abgeschnitten.
; A_OSPR bis A_OH merken, was zuletzt wirklich auf dem Bildschirm
; stand; nur so kann render alte Stellen gezielt uebermalen.
; Figur (slot)
%define A_TYPE 0
%define A_ST   1                    ; 1 lebt, 2 getroffen
%define A_X    2                    ; 1/16 Pixel
%define A_Y    4
%define A_VX   6
%define A_VY   8
%define A_T    10                   ; Zaehler
%define A_SPR  12                   ; Bild, 0xff = unsichtbar
%define A_MIR  13                   ; gespiegelt
%define A_MAP  14                   ; Farbtabelle
%define A_CLIP 16                   ; darunter unsichtbar (Versteck)
%define A_P    18
%define A_Q    20
%define A_OSPR 22                   ; so steht sie auf dem Bildschirm
%define A_OMIR 23
%define A_OX   24
%define A_OY   26
%define A_OW   28                   ; 0 = nicht zu sehen
%define A_OH   30
%define ASIZE  32
%define NOSPR  0xff

; T_STAT/T_TWK/T_SMOKE sind feste Deko, T_EFF/T_LABEL kurzlebige
; Wirkungen (Spritzen, Punktezahl), der Rest ist spielbar bzw. Bonus.
%define T_FLY   1                   ; Wichtel am Ballon
%define T_MINI  2                   ; ... weit weg
%define T_SLED  3
%define T_SKI   4
%define T_PEEK  5                   ; schaut aus einem Versteck
%define T_OWL   6                   ; Eilpost-Eule: nicht treffen
%define T_EFF   7
%define T_BALL  8
%define T_LABEL 9
%define T_FLAKE 10
%define T_TWK   11
%define T_SMOKE 12
%define T_LAN   13
%define T_MAN   14
%define T_STAT  15

; folge, spaetere Plaetze liegen also oben. Laternen und Schneemann
; sitzen fest, Wichtel teilen sich fern (klein) und nah (gross),
; Baelle, Zahlen und Schneeflocken liegen immer ueber allem.
; Die Bereichsgroessen begrenzen zugleich, wie viele es je geben kann.
%define S_LAN   6                   ; Plaetze von hinten nach vorn
%define S_FAR   11
%define S_NEAR  14
%define S_MAN   20
%define S_EFF   23
%define S_BALL  29
%define S_LABEL 33
%define S_FLAKE 37
%define S_LOGO  47
%define NS      49
%define SLOT(n) (slots+(n)*ASIZE)

; das Schieben um 4 (Pixel <-> 1/16 Pixel) ohne CL zu zerstoeren.
; SAR4 ist die vorzeichenrichtige Fassung fuer negative Positionen.
%macro SHR4 1
 shr %1,1
 shr %1,1
 shr %1,1
 shr %1,1
%endmacro
%macro SAR4 1
 sar %1,1
 sar %1,1
 sar %1,1
 sar %1,1
%endmacro
%macro SHL4 1
 shl %1,1
 shl %1,1
 shl %1,1
 shl %1,1
%endmacro

; Fenster vorhanden (V_WIN), gerettetes DS:SI des Aufrufers (V_ODS/
; V_OSI), Fenstermass (V_FW/V_FH) und Info-Zustand. Die genauen
; Nachrichten- und Ressourcen-Nummern kommen aus ensemble12.inc bzw.
; dem postbuild; sie sind Vorgaben des Geruests, keine Spielwerte.
; Prozessdaten, wie in der SDK-Vorlage / Sokoban
%define V_WIN     0xAE
%define V_ODS     0xC0
%define V_OSI     0xC2
%define VIS_CLASS 0x100
%define V_FW   0xC4
%define V_FH   0xC6
%define V_WTAB 0xC8
%define V_INFO 0xCA
%define UI_RES   3
%define D_DLG    0xac               ; Info-Dialog (postbuild.pl)
%define INFO_W   300
%define INFO_H   262
%define FONT_BERK 0x0202
%define C_DLG    7
%define VIS_RES   11
%define VIS_CHUNK 0x22
%define MSG_TICK  0x0c30

; Aufrufer. VIS_ENTER rettet DS:SI und macht DS zu den Prozessdaten,
; damit [V_...] ohne Segmentangabe trifft; vis_ret stellt es wieder her.
; Spielvariablen liegen dagegen im Code-Segment und stehen mit [cs:...].
%macro VIS_ENTER 0
 mov [es:V_ODS],ds
 mov [es:V_OSI],si
 push es
 pop ds
%endmacro

; Info-Dialog und die eigene Tick-Nachricht, die sich selbst nachlegt.
G1_METHOD 0x0a01, app_open
G1_METHOD 0x0a03, app_close
G1_METHOD 0x0004, meta_attach
G1_METHOD 0x0057, view_closed
G1_METHOD 0x0049, info_exposed
G1_METHOD 0x007b, info_kbd
G1_METHOD 0x0c03, info_menu
G1_METHOD 0x0c04, info_ok
G1_METHOD MSG_TICK, tick
G1_METHOD 0x0005, meta_detach
; Taste, Mausklick, Schliessen und die Menuepunkte. Die Nummernfolge
; in den dw-Zeilen muss zur Reihenfolge der Adressen darunter passen;
; m_* sind die Menues, die uebrigen die Fensterereignisse.
vis_class_table:
 db 'G1VISCLS'
 dw 12
 dw 0x2071,0x0049,0x007b,0x00c3,0x0057
 dw 0x0c10,0x0c11,0x0c12,0x0c13
 dw 0x0c20,0x0c21,0x0c22
 dw vis_draw,vis_exposed,vis_kbd_char,vis_start_select,vis_closed
 dw m_sound,m_snow,m_list,m_clear
 dw m_new,m_pause,m_reload

; KCALL 489 ist dieser Weitergabe-Aufruf des Geruests (Name steht in
; ensemble12.inc, hier nur die Nummer).
app_open:
 push es
 pop ds
 mov word [V_WIN],0
 mov di,PROCESS_CLASS
 KCALL 489
 retf

; The application ends: stop the tick loop before its window goes away. A tick
; that draws while GEOS closes the window ends in "bad handle passed to
; system" (seen in GeoWorks 1.28).
meta_detach:
 mov word [es:V_WIN],0
 mov di,PROCESS_CLASS
 KCALL 489
 retf

; das und hoert auf, statt in ein verschwindendes Fenster zu zeichnen.
app_close:
 mov word [es:V_WIN],0
 xor cx,cx
 retf

meta_attach:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

; gilt das Schliessen ihm, sonst dem Spielfenster (Tick anhalten).
view_closed:
 cmp word [V_INFO],0
 je .main
 mov word [V_INFO],0
 jmp .super
.main:
 mov word [V_WIN],0
.super:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

; ---------------------------------------------------------------- info dialog
; Unveraendert aus Sokoban 1.0 (BeispielApp 2.4).
; und der Oberflaeche das Oeffnen ueberlassen.
info_menu:
 mov word [V_INFO],1
 mov ax,0x4197                    ; MSG_GEN_INTERACTION_INITIATE
 mov si,D_DLG
 call info_ui_call
 retf

info_ok:
 retf

; Loslassen/Umschalt (DL-Bits) und alles andere geht an die Oberklasse.
info_kbd:
 test dl,0x81
 jnz .pass
 cmp cl,0x1b                      ; ESC
 jne .pass
 cmp word [V_INFO],1
 jne .pass
 mov ax,0x419a                    ; MSG_GEN_INTERACTION_DISMISS
 mov si,D_DLG
 call info_ui_call
 retf
.pass:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

; BX/DI des Aufrufers bleiben erhalten, AX wird ueber den Handle-Aufruf
; gerettet, weil KCALL 150 sein Ergebnis in BX liefert.
info_ui_call:
 push bx
 push di
 push ax
 mov bx,UI_RES
 KCALL 150                        ; GeodeGetResourceHandle
 pop ax
 mov di,0x80c0
 KCALL 169                        ; ObjMessage (call)
 pop di
 pop bx
 ret

; klammern, Mass bestimmen, malen, Zustand wieder freigeben.
info_exposed:
 mov di,cx
 KCALL 211                        ; GrCreateState
 KCALL 446                        ; GrBeginUpdate
 call info_bounds
 call info_paint
 KCALL 447                        ; GrEndUpdate
 KCALL 212                        ; GrDestroyState
 retf

; info_paint mit einfachen Koordinaten arbeiten kann. CX/DX werden
; zu Breite/Hoehe (einschliesslich, daher inc) und gemerkt.
; Die Register werden um den Verschiebe-Aufruf herum gerettet, weil
; er dieselben Register als Eingabe braucht.
info_bounds:
 push di
 KCALL 440                        ; GrGetWinBounds
 pop di
 push ax
 push bx
 push cx
 push dx
 mov si,ax
 or si,bx
 jz .not
 mov dx,ax
 xor cx,cx
 xor ax,ax
 push di
 KCALL 310                        ; GrApplyTranslation
 pop di
.not:
 pop dx
 pop cx
 pop bx
 pop ax
 sub cx,ax
 sub dx,bx
 inc cx
 inc dx
 mov [V_FW],cx
 mov [V_FH],dx
 ret

; Groesse 1 heisst Logo-Bild, sonst Schriftgroesse mit zentriertem
; Text. SI laeuft durch die Tabelle, bis eine 0 das Ende markiert;
; nach jedem Text wird bis zu seiner End-0 vorgespult.
info_paint:
 mov al,C_DLG
 push di
 xor ah,ah
 KCALL 355                        ; GrSetAreaColor
 pop di
 xor ax,ax
 xor bx,bx
 mov cx,[V_FW]
 mov dx,[V_FH]
 push di
 KCALL 336                        ; GrFillRect
 pop di
 mov al,0
 push di
 xor ah,ah
 KCALL 359                        ; GrSetTextColor
 pop di
 mov si,info_tab
.l:
 mov al,[cs:si]
 or al,al
 jz .d
 mov bx,[cs:si+1]
 add si,3
 cmp al,1
 je .logo
 xor ah,ah
 push si
 push bx
 call info_font
 pop bx
 pop si
 call info_center
.skip:
 mov al,[cs:si]
 inc si
 or al,al
 jnz .skip
 jmp .l
.logo:
 push si
 mov ax,[V_FW]
 sub ax,72
 sar ax,1
 push di
 push ds
 push cs
 pop ds
 mov si,logo_bmp
 xor dx,dx
 xor cx,cx
 KCALL 326                        ; GrDrawBitmap
 pop ds
 pop di
 pop si
 jmp .l
.d:
 ret

; Breitentabelle merken (ab 12 die 12er-, sonst die 10er-Tabelle),
; damit info_center die Textbreite ohne GEOS-Aufruf summieren kann.
info_font:
 push di
 mov bx,bw10
 cmp ax,12
 jb .t
 mov bx,bw12
.t:
 mov [V_WTAB],bx
 mov dx,ax
 mov cx,FONT_BERK
 xor ah,ah
 KCALL 366                        ; GrSetFont
 pop di
 push di
 xor al,al
 mov ah,0xff
 KCALL 362                        ; GrSetTextStyle
 pop di
 ret

; (Zeichen unter Leerzeichen zaehlen nicht mit). Danach steht der
; Text mittig: (Fensterbreite - Textbreite)/2, nie negativ.
; DS wechselt kurz auf CS, weil der Text im Code-Segment liegt.
info_center:
 push bx
 xor dx,dx
 push si
.w:
 mov al,[cs:si]
 or al,al
 jz .e
 inc si
 sub al,0x20
 jb .w
 xor ah,ah
 mov bx,ax
 add bx,[V_WTAB]
 mov al,[cs:bx]
 add dx,ax
 jmp .w
.e:
 pop si
 pop bx
 mov ax,[V_FW]
 sub ax,dx
 sar ax,1
 jns .x
 xor ax,ax
.x:
 push di
 push si
 push ds
 push cs
 pop ds
 xor cx,cx
 KCALL 330                        ; GrDrawText
 pop ds
 pop si
 pop di
 ret

; Erfahrungswerte ohne Ableitung; Umlaute stehen als GEOS-Zeichen.
; Groesse, y, Text (GEOS-Zeichen: 0x8A ae, 0x9A oe, 0x9F ue, 0xA7 sz)
info_tab:
 db 12
 dw 6
 db 'Wichtelwurf',0
 db 12
 dw 24
 db 'Version 1.0',0
 db 1
 dw 46
%ifdef LANG_EN
 db 10
 dw 126
 db 'Cheeky gnomes tease a snowy',0
 db 10
 dw 140
 db 'mountain village: throw snowballs!',0
 db 10
 dw 154
 db 'Own code, characters and graphics',0
 db 10
 dw 168
 db 'in 8086 assembler for GeoWorks 1.*',0
%else
 db 10
 dw 126
 db 'Freche Wichtel necken ein Bergdorf:',0
 db 10
 dw 140
 db 'Wirf mit Schneeb',0x8A,'llen!',0
 db 10
 dw 154
 db 'Eigener Code, eigene Figuren, Grafik',0
 db 10
 dw 168
 db 'in 8086-Assembler f',0x9F,'r GeoWorks 1.*',0
%endif
 db 12
 dw 190
 db '2026 ',0xA9,' by M',0x9A,'llerjaner',0
 db 12
 dw 208
 db 'Johannes M',0x9A,'ller, Syhra',0
 db 10
 dw 228
%ifdef LANG_EN
 db 'Apache License 2.0',0
%else
 db 'Apache-Lizenz 2.0',0
%endif
 db 10
 dw 242
 db 'Build: 20261223-WIWU1',0
 db 0

; ---------------------------------------------------------------- Menues
; Sie aendern nur den Zustand; gezeichnet wird beim naechsten Tick.
; vis_ret mit dem geretteten DS:SI zurueckkehren. Gezeichnet wird
; erst im Tick, Menues malen nie selbst.
m_new:
 VIS_ENTER
 call new_game
 jmp vis_ret
m_pause:
 VIS_ENTER
 call toggle_pause
 jmp vis_ret
m_reload:
 VIS_ENTER
 call start_reload
 jmp vis_ret
m_sound:
 VIS_ENTER
 call toggle_sound
 jmp vis_ret
m_snow:
 VIS_ENTER
 xor byte [cs:snowon],1
 call save_scores
 jmp vis_ret
m_list:                              ; Bestenliste steht auf der Titeltafel
 VIS_ENTER
 cmp byte [cs:inited],0
 je .r
 call show_title
.r:
 jmp vis_ret
m_clear:
 VIS_ENTER
 xor bx,bx
.l:
 mov word [cs:scores+bx],0
 inc bx
 inc bx
 cmp bx,10
 jb .l
 call save_scores
 mov byte [cs:full],1
 jmp vis_ret

; der Leiste zeigen und die Wahl sichern (save_scores als Sprungziel).
toggle_sound:
 xor byte [cs:soundon],1
 call sound_off
 mov si,t_son
 cmp byte [cs:soundon],0
 jne .m
 mov si,t_soff
.m:
 call message
 jmp save_scores

; die Tafel zeigt den Pausenhinweis, full erzwingt ein Neuzeichnen.
toggle_pause:
 cmp byte [cs:mode],M_PLAY
 jne .n
 mov byte [cs:mode],M_PAUSE
 mov byte [cs:panelon],1
 mov byte [cs:full],1
 ret
.n:
 cmp byte [cs:mode],M_PAUSE
 jne .r
 mov byte [cs:mode],M_PLAY
 mov byte [cs:panelon],0
 mov byte [cs:full],1
.r:
 ret

; ---------------------------------------------------------------- Vis-Objekt
; Spiel anlegen (Speicher, feste Figuren, Bestenliste). Danach Mass
; und Lage bestimmen, alles malen und, falls noch nicht geschehen,
; die Tick-Kette starten (running verhindert doppelte Ketten).
vis_draw:
 VIS_ENTER
 mov word [V_WIN],1
 mov di,bp
 cmp byte [cs:inited],0
 jne .paint
 push di
 call init_game
 pop di
 cmp byte [cs:inited],0
 je .nomem
.paint:
 call win_bounds
 call layout
 call paint_all
 cmp byte [cs:running],0
 jne .r
 mov byte [cs:running],1
 call post_tick
.r:
 jmp vis_ret
.nomem:                                 ; kein Speicher fuer die Bilder
 mov al,8
 call set_area
 xor ax,ax
 xor bx,bx
 mov cx,4000
 mov dx,3000
 call fill_rect
 jmp vis_ret

; (sie loest das Neuzeichnen aus).
vis_exposed:
 VIS_ENTER
 mov word [V_WIN],1
 mov ax,0x0049
 jmp vis_super

; Fenster zu oder Symbol: der Tick muss anhalten (Zeichnen ohne Fenster ist
; ein schwerer Fehler) und der Lautsprecher schweigen.
vis_closed:
 VIS_ENTER
 mov word [V_WIN],0
 call sound_off
 mov ax,0x0057
 jmp vis_super

; wiederherstellen und weit zurueckkehren (retf, GEOS ruft far).
vis_ret:
 mov si,[V_OSI]
 mov ds,[V_ODS]
 retf

; dafuer ES wieder auf die Prozessdaten und DS:SI zuruecksetzen.
vis_super:
 push ds
 pop es
 mov si,[V_OSI]
 mov ds,[V_ODS]
 mov di,VIS_CLASS
 KCALL 489
 retf

; Tasten: DL Bit 0 = losgelassen, Bit 7 = Umschalttaste
; (auch als Sondercode 0x8d) heisst weiter/starten, Leertaste fuellt
; im Spiel nach und startet sonst, N/P/T sind Neu/Pause/Ton.
; or al,0x20 macht Grossbuchstaben klein, damit beide Schreibweisen
; gehen. Behandelte Tasten melden 0x8000 ("verbraucht"), der Rest
; geht an die Oberklasse, damit Menue-Hotkeys weiter funktionieren.
vis_kbd_char:
 VIS_ENTER
 cmp byte [cs:inited],0
 je .pass
 test dl,0x81
 jnz .pass
 cmp ch,0xff
 jne .ascii
 cmp cl,0x8d                     ; Eingabe
 je .go
 jmp .pass
.ascii:
 mov al,cl
 cmp al,' '
 je .space
 cmp al,13
 je .go
 or al,0x20
 cmp al,'n'
 je .new
 cmp al,'p'
 je .pause
 cmp al,'t'
 je .sound
%ifdef LANG_EN
 cmp al,'s'
 je .sound
%endif
.pass:
 mov ax,0x007b
 jmp vis_super
.space:
 cmp byte [cs:mode],M_PLAY
 jne .go
 call start_reload
 jmp .eaten
.go:
 call go_on
 jmp .eaten
.new:
 call new_game
 jmp .eaten
.pause:
 call toggle_pause
 jmp .eaten
.sound:
 call toggle_sound
.eaten:
 mov ax,0x8000
 jmp vis_ret

; Klick oder Leertaste, wenn eine Tafel zu sehen ist
; nach Spielende erst nach kurzer Sperre (overt) neu starten, damit
; der letzte Wurf-Klick nicht gleich die naechste Runde beginnt.
; Vom Titel aus startet der Klick sofort.
go_on:
 mov al,[cs:mode]
 cmp al,M_PLAY
 je .r
 cmp al,M_PAUSE
 jne .n
 jmp toggle_pause
.n:
 cmp al,M_OVER
 jne .start
 cmp word [cs:overt],14          ; nicht aus Versehen weiterklicken
 jb .r
.start:
 jmp new_game
.r:
 ret

; Linke Maustaste: werfen
; abziehen, bei 2x halbieren). Ausserhalb wird ignoriert, ein Klick
; in die Leiste fuellt Schneebaelle nach, sonst fliegt ein Ball.
; Ohne fertige Lage (laid=0) oder ausserhalb des Spiels: weiter/start.
vis_start_select:
 VIS_ENTER
 cmp byte [cs:laid],0
 je .done
 cmp byte [cs:mode],M_PLAY
 je .play
 call go_on
 jmp .done
.play:
 mov ax,cx
 sub ax,[cs:ox0]
 mov bx,dx
 sub bx,[cs:oy0]
 cmp word [cs:scale],1
 je .s1
 sar ax,1
 sar bx,1
.s1:
 or ax,ax
 js .done
 cmp ax,SW
 jge .done
 or bx,bx
 js .done
 cmp bx,SH
 jl .throw
 call start_reload               ; Klick in die Leiste
 jmp .done
.throw:
 call throw_ball
.done:
 mov ax,0x8000
 jmp vis_ret

; AX, BX = Ziel in der Landschaft
; Vorrat startet stattdessen das Nachfuellen. Ziel AX/BX wird in
; A_P/A_Q gemerkt (die Flugbahn rechnet h_ball daraus), ein Ball aus
; dem Vorrat abgezogen und die Leistenanzeige als veraendert markiert.
; Ist kein Ballplatz frei, passiert einfach nichts.
throw_ball:
 cmp word [cs:reloadt],0
 jne .r
 cmp word [cs:ammo],0
 je start_reload
 push ax
 push bx
 mov ax,S_BALL
 mov cx,4
 call free_slot
 pop cx
 pop ax
 jc .r
 mov byte [cs:bx+A_TYPE],T_BALL
 mov [cs:bx+A_P],ax
 mov [cs:bx+A_Q],cx
 dec word [cs:ammo]
 inc word [cs:thrown]
 or byte [cs:huddirty],4
 mov si,snd_throw
 jmp play_sound
.r:
 ret

; einmal gleichzeitig; reloadt zaehlt in step herunter, je Ball
; drei Schritte. Die Meldung erklaert die Wartezeit in der Leiste.
start_reload:
 cmp byte [cs:mode],M_PLAY
 jne .r
 cmp word [cs:ammo],NBALLS
 jae .r
 cmp word [cs:reloadt],0
 jne .r
 mov word [cs:reloadt],3
 mov si,t_reload
 jmp message
.r:
 ret

; SI = Text (mit 0 am Ende): kurz rechts in der Leiste zeigen
; huddirty-Bit 8 sorgt dafuer, dass die Leiste sie auch malt.
message:
 mov [cs:msgptr],si
 mov word [cs:msgt],24
 or byte [cs:huddirty],8
 ret

; ---------------------------------------------------------------- Tick
; legen (MF_FORCE_QUEUE). So bleibt die Schleife am Leben, ohne
; dass GEOS blockiert; TimerSleep im Tick bremst sie.
post_tick:
 KCALL 149                       ; GeodeGetProcessHandle -> BX
 mov ax,MSG_TICK
 xor cx,cx
 xor si,si
 xor dx,dx
 xor bp,bp
 mov di,0x4000                   ; MF_FORCE_QUEUE
 KCALL 169                       ; ObjMessage
 ret

; Sonst sagt die Differenz des BIOS-Zaehlers (18,2 Hz), wie viele
; Spielschritte seit dem letzten Tick faellig sind: hoechstens drei,
; damit ein langsamer Rechner Bilder auslaesst statt endlos
; nachzuholen. Kein Schritt faellig, aber full gesetzt: nur malen.
; In Pause laeuft der Ton weiter, die Spielwelt steht still.
; Danach Teil- oder Vollbild malen, kurz schlafen, naechsten Tick legen.
tick:
 push es
 pop ds
 cmp word [V_WIN],0
 jne .on
 mov byte [cs:running],0         ; Fenster weg: anhalten
 call sound_off
 retf
.on:
 push es
 mov ax,0x40
 mov es,ax
 mov ax,[es:0x6c]                ; BIOS-Zaehler
 pop es
 mov bx,ax
 xchg [cs:biost],bx
 sub ax,bx
 jnz .some
 cmp byte [cs:full],0
 je .sleep
 xor ax,ax
 jmp .draw
.some:
 cmp ax,3
 jbe .n
 mov ax,3
.n:
 mov [cs:steps],ax
.step:
 call sound_step
 cmp byte [cs:mode],M_PAUSE
 je .no
 call step
.no:
 dec word [cs:steps]
 jnz .step
.draw:
 call gs_begin
 jc .sleep
 cmp byte [cs:full],0
 je .part
 call paint_all
 jmp .end
.part:
 call render
 call paint_hud
.end:
 call gs_end
.sleep:
 mov ax,1
 KCALL 184                       ; TimerSleep
 call post_tick
 retf

; ---------------------------------------------------------------- Spielablauf
; (gesperrt und genullt, sonst spaeter kein Zeichnen), Zufall und
; Spieluhr aus dem BIOS-Zaehler saeen, Bestenliste laden.
; Dann die festen Figuren aus statics in ihre Plaetze schreiben
; (Platz, Art, Bild, Merkfeld, x, y; Lage gleich in 1/16 Pixel)
; und die Schneeflocken ueber die ganze Hoehe verteilen, damit es
; vom ersten Bild an schneit statt erst von oben anzufangen.
; Erst wenn alles steht, gilt inited=1 und der Titel erscheint.
init_game:
 mov ax,BLKSIZE
 mov cx,0xc000
 KCALL 0                         ; MemAlloc, gesperrt und mit Nullen
 jc .r
 mov [cs:gseg],ax
 push es
 mov ax,0x40
 mov es,ax
 mov ax,[es:0x6c]
 pop es
 mov [cs:seed],ax
 mov [cs:biost],ax
 call load_scores
 ; feste Figuren
 mov si,statics
.l:
 mov al,[cs:si]
 cmp al,NOSPR
 je .flakes
 call slot_ptr                   ; AL -> BX
 call clear_slot
 mov al,[cs:si+1]
 mov [cs:bx+A_TYPE],al
 mov byte [cs:bx+A_ST],0
 mov al,[cs:si+2]
 mov [cs:bx+A_SPR],al
 mov al,[cs:si+3]
 xor ah,ah
 mov [cs:bx+A_P],ax
 mov ax,[cs:si+4]
 SHL4 ax
 mov [cs:bx+A_X],ax
 mov ax,[cs:si+6]
 SHL4 ax
 mov [cs:bx+A_Y],ax
 add si,8
 jmp .l
.flakes:
 mov bx,SLOT(S_FLAKE)
 mov cx,S_LOGO-S_FLAKE
.f:
 push cx
 call clear_slot
 mov byte [cs:bx+A_TYPE],T_FLAKE
 call new_flake
 mov ax,SH
 call rnd_ax
 SHL4 ax
 mov [cs:bx+A_Y],ax
 pop cx
 add bx,ASIZE
 loop .f
 mov byte [cs:inited],1
 call show_title
.r:
 ret

; zurueckgesetzt, Vollbild-Malen angefordert.
show_title:
 mov byte [cs:mode],M_TITLE
 mov byte [cs:panelon],1
 mov byte [cs:SLOT(S_LOGO)+A_SPR],SP_LOGO0
 mov byte [cs:SLOT(S_LOGO+1)+A_SPR],SP_LOGO1
 mov word [cs:elapsed],0
 mov word [cs:reloadt],0
 mov byte [cs:full],1
 ret

; festen Figuren (Laternen, Schneemann, Deko, Flocken) stehen lassen;
; Logo ausblenden, alle Zaehler nullen, Laternen loeschen, Vorrat
; und Zeit fuellen. spawnt=8 gibt eine kurze Anlaufzeit, bevor der
; erste Wichtel kommt (Erfahrungswert).
new_game:
 cmp byte [cs:inited],0
 je .r
 mov bx,SLOT(S_FAR)
.c:
 cmp bx,SLOT(S_MAN)              ; Wichtel, Eulen
 jb .clear
 cmp bx,SLOT(S_EFF)
 jb .keep
.clear:
 call clear_slot
.keep:
 add bx,ASIZE
 cmp bx,SLOT(S_FLAKE)
 jb .c
 mov byte [cs:SLOT(S_LOGO)+A_SPR],NOSPR
 mov byte [cs:SLOT(S_LOGO+1)+A_SPR],NOSPR
 xor ax,ax
 mov [cs:score],ax
 mov [cs:thrown],ax
 mov [cs:hits],ax
 mov [cs:serie],ax
 mov [cs:bestserie],ax
 mov [cs:elapsed],ax
 mov [cs:reloadt],ax
 mov [cs:msgt],ax
 mov [cs:lanbonus],ax
 mov [cs:panelon],al
 mov [cs:manused],al
 mov [cs:SLOT(S_MAN)+A_T],ax
 mov bx,SLOT(S_LAN)
.lan:
 mov [cs:bx+A_ST],al
 add bx,ASIZE
 cmp bx,SLOT(S_LAN+5)
 jb .lan
 mov word [cs:ammo],NBALLS
 mov word [cs:timeleft],ROUND
 mov word [cs:spawnt],8
 mov byte [cs:mode],M_PLAY
 mov byte [cs:full],1
 mov si,snd_start
 jmp play_sound
.r:
 ret

; die fuenf Plaetze einsortieren. Die Schleife sucht den ersten
; kleineren Wert; ab dort wird jeder Eintrag einen Platz weiter-
; geschoben (xchg traegt den verdraengten Wert mit). place merkt
; den Rang fuer die Tafel, 0 heisst nicht in der Liste. Null Punkte
; kommen nie hinein. Gesichert wird nur bei einem Eintrag.
game_over:
 mov byte [cs:mode],M_OVER
 mov byte [cs:panelon],1
 mov byte [cs:full],1
 mov word [cs:overt],0
 mov word [cs:reloadt],0
 ; Baelle im Flug verschwinden
 mov bx,SLOT(S_BALL)
.b:
 call clear_slot
 add bx,ASIZE
 cmp bx,SLOT(S_LABEL)
 jb .b
 ; in die Bestenliste einsortieren; place = 1..5 oder 0
 mov byte [cs:place],0
 mov ax,[cs:score]
 or ax,ax
 jz .snd
 xor bx,bx
.f:
 cmp ax,[cs:scores+bx]
 ja .ins
 inc bx
 inc bx
 cmp bx,10
 jb .f
 jmp .snd
.ins:
 mov cx,bx
 shr cx,1
 inc cx
 mov [cs:place],cl
.sh:
 xchg ax,[cs:scores+bx]
 inc bx
 inc bx
 cmp bx,10
 jb .sh
 call save_scores
.snd:
 mov si,snd_over
 cmp byte [cs:place],1
 jne .p
 mov si,snd_record
.p:
 jmp play_sound

; 1/18 Sekunde
; und ihren Art-Behandler (handlers-Tabelle, BX=Figur). Danach die
; langsamen Zaehler: Meldung ablaufen lassen, Laternen-Bonuszeit
; beenden (alle Laternen aus), Spielzeit nur im Spiel und nur bis
; zur Rundengrenze zaehlen, Nachschub-Timer faellig werden lassen.
; Ausserhalb des Spiels zaehlt overt (Sperre/Tafelzeit) weiter.
; Im Spiel fuellt reloadt alle drei Schritte einen Ball nach und
; timeleft laeuft bis game_over herunter. huddirty markiert dabei
; genau die Leisten-Teile, die sich sichtbar geaendert haben.
step:
 inc word [cs:clk]
 xor cx,cx
 mov bx,slots
.l:
 mov al,[cs:bx+A_TYPE]
 or al,al
 jz .n
 xor ah,ah
 shl ax,1
 mov si,ax
 push bx
 inc word [cs:bx+A_T]
 call [cs:handlers+si]
 pop bx
.n:
 add bx,ASIZE
 cmp bx,SLOT(NS)
 jb .l
 ; Mitteilung laeuft ab
 cmp word [cs:msgt],0
 je .m
 dec word [cs:msgt]
 jnz .m
 or byte [cs:huddirty],8
.m:
 cmp word [cs:lanbonus],0
 je .lb
 dec word [cs:lanbonus]
 jnz .lb
 mov bx,SLOT(S_LAN)              ; alle Laternen gehen wieder aus
.off:
 mov byte [cs:bx+A_ST],0
 add bx,ASIZE
 cmp bx,SLOT(S_LAN+5)
 jb .off
.lb:
 cmp word [cs:elapsed],ROUND
 jae .e
 cmp byte [cs:mode],M_PLAY
 jne .e
 inc word [cs:elapsed]
.e:
 dec word [cs:spawnt]
 jns .sp
 call spawn
.sp:
 cmp byte [cs:mode],M_PLAY
 je .play
 cmp word [cs:overt],1000
 jae .r
 inc word [cs:overt]
.r:
 ret
.play:
 cmp word [cs:reloadt],0
 je .time
 dec word [cs:reloadt]
 jnz .time
 inc word [cs:ammo]
 or byte [cs:huddirty],4
 mov si,snd_ball
 call play_sound
 cmp word [cs:ammo],NBALLS
 jae .time
 mov word [cs:reloadt],3
.time:
 or byte [cs:huddirty],2
 dec word [cs:timeleft]
 jnz .r
 jmp game_over

; Zeiger auf die 32 Bytes der Figur im Code-Segment.
; ---- Hilfen fuer Figuren
; AL = Nummer -> BX
slot_ptr:
 xor ah,ah
 mov bx,ax
 SHL4 bx
 shl bx,1
 add bx,slots
 ret

; BX = Figur: frei machen; was auf dem Bildschirm steht, bleibt bekannt
; lassen: render muss noch wissen, wo das alte Bild zu loeschen ist.
; Vorgabewerte: lebt, kein Bild, keine Spiegelung, echte Farben,
; keine Versteck-Abschneidung (A_CLIP = unterhalb der Landschaft).
clear_slot:
 mov byte [cs:bx+A_TYPE],0
 mov byte [cs:bx+A_ST],1
 mov word [cs:bx+A_T],0
 mov byte [cs:bx+A_SPR],NOSPR
 mov byte [cs:bx+A_MIR],0
 mov word [cs:bx+A_MAP],identity
 mov word [cs:bx+A_CLIP],SH
 ret

; AX = erster Platz, CX = Anzahl -> BX = freier Platz, CF = 1: keiner
; Vorgabewerten belegen; CF=1 heisst Bereich voll, Aufrufer lassen
; die Figur dann einfach weg statt abzustuerzen.
free_slot:
 call slot_ptr
.l:
 cmp byte [cs:bx+A_TYPE],0
 je .ok
 add bx,ASIZE
 loop .l
 stc
 ret
.ok:
 call clear_slot
 clc
 ret

; fuer ein Spiel gut genug; die Konstanten sind die ueblichen Werte
; dieser Bauart, im Code nicht weiter begruendet. Zurueck kommt ein
; Wert 0..32767 aus den oberen Bits, weil die unteren bei dieser
; Bauart am staerksten mustern.
random:                              ; -> AX = 0..32767
 push dx
 mov ax,[cs:seed]
 mov dx,25173
 mul dx
 add ax,13849
 mov [cs:seed],ax
 mov al,ah
 mov ah,[cs:seed]
 and ah,0x7f
 pop dx
 ret

; AX = Grenze -> AX = 0..Grenze-1
; Grenzen praktisch gleichverteilt genug und spart Tabellen.
rnd_ax:
 push dx
 push cx
 mov cx,ax
 call random
 xor dx,dx
 div cx
 mov ax,dx
 pop cx
 pop dx
 ret

; ---- neue Wichtel
; (20..27 Schritte, im Rundenverlauf bis zu 12 kuerzer, damit es
; gegen Ende lebhafter wird), dann die Art aus spawntab ziehen
; (die Tabelle ist die Gewichtung: Ballon und Versteck haeufig,
; Eule selten). Kleine/ferne Arten bekommen ferne Plaetze, der Rest
; nahe. Muetzenfarbe aus vier Tabellen, Tempo mit Zufalls- und
; Zeitanteil (spaeter schneller). Alle Zahlen hier sind Spiel-
; balance-Erfahrungswerte, nicht aus etwas abgeleitet.
spawn:
 mov ax,8
 call rnd_ax
 add ax,20
 mov dx,[cs:elapsed]
 mov cl,7
 shr dx,cl                       ; 0..12: es wird immer lebhafter
 sub ax,dx
 mov [cs:spawnt],ax
 mov ax,16
 call rnd_ax
 mov si,ax
 mov dl,[cs:spawntab+si]
 mov ax,S_NEAR
 mov cx,S_MAN-S_NEAR
 cmp dl,T_MINI
 je .far
 cmp dl,T_SKI
 jne .get
.far:
 mov ax,S_FAR
 mov cx,S_NEAR-S_FAR
.get:
 call free_slot
 jc .r
 ; Muetze und Ballon bekommen eine von vier Farben
 push dx
 mov ax,4
 call rnd_ax
 SHL4 ax
 add ax,maps
 mov [cs:bx+A_MAP],ax
 mov ax,8
 call rnd_ax
 mov cx,ax                       ; CX = 0..7
 mov ax,[cs:elapsed]             ; Tempozuschlag 0..12
 push cx
 mov cl,7
 shr ax,cl
 pop cx
 add cx,ax
 pop dx
 mov [cs:bx+A_TYPE],dl
 cmp dl,T_PEEK
 je .peek
 cmp dl,T_SLED
 je .sled
 cmp dl,T_SKI
 je .ski
 cmp dl,T_OWL
 je .owl
 cmp dl,T_MINI
 je .mini
; Schritt, AX=Hoehenbereich, SI=oberste Hoehe. Ballon langsam und
; hoch, Mini kleiner und tiefer, Eule schnell (sie soll schwer zu
; treffen sein und bestraft Treffer). Richtung per Zufallsbit;
; wer von rechts kommt, wird gespiegelt und startet am rechten Rand,
; die anderen links ausserhalb, damit sie hereinfliegen statt poppen.
 mov dx,34                       ; Ballon: 2 bis 3,2 Pixel je Schritt
 mov ax,90
 mov si,4
 jmp .air
.mini:
 mov dx,24
 mov ax,60
 mov si,10
 jmp .air
.owl:
 mov word [cs:bx+A_MAP],identity
 mov dx,58
 mov ax,110
 mov si,20
.air:                             ; DX = Tempo, AX = Hoehenbereich, SI = ab
 add dx,cx
 call rnd_ax
 add ax,si
 SHL4 ax
 mov [cs:bx+A_Q],ax
 mov [cs:bx+A_Y],ax
 call random
 test al,1
 jz .left
 mov [cs:bx+A_VX],dx
 mov word [cs:bx+A_X],-60*16
.r:
 ret
.left:
 neg dx
 mov [cs:bx+A_VX],dx
 mov word [cs:bx+A_X],SW*16
 mov byte [cs:bx+A_MIR],1
 ret
; Ski kommt von rechts (gespiegelt, negatives Tempo). Die Hoehe
; rechnet der Behandler aus x, darum steht hier nur Tempo und Start.
.sled:
 add cx,84
 mov [cs:bx+A_VX],cx
 mov word [cs:bx+A_X],-70*16
 ret
.ski:
 add cx,44
 neg cx
 mov [cs:bx+A_VX],cx
 mov word [cs:bx+A_X],SW*16
 mov byte [cs:bx+A_MIR],1
 ret
; pruefen, ob dort schon einer sitzt (sonst Platz wieder freigeben).
; Lage und Abschneidekante kommen aus spots; hinter der Schneemauer
; (Platz 3) darf er zusaetzlich seitlich versetzt auftauchen.
; A_VX merkt hier keine Geschwindigkeit, sondern wie lange er oben
; bleibt: frueh laenger, spaet kuerzer (schwerer zu treffen).
.peek:
 mov ax,5
 call rnd_ax
 mov dx,ax
 ; Versteck schon besetzt?
 mov si,SLOT(S_NEAR)
.busy:
 cmp si,bx
 je .nb
 cmp byte [cs:si+A_TYPE],T_PEEK
 jne .nb
 cmp [cs:si+A_P],dx
 jne .nb
 mov byte [cs:bx+A_TYPE],0
 ret
.nb:
 add si,ASIZE
 cmp si,SLOT(S_MAN)
 jb .busy
 mov [cs:bx+A_P],dx
 mov si,dx
 shl si,1
 shl si,1
 mov ax,[cs:spots+si]
 cmp dx,3                        ; Schneemauer: irgendwo dahinter
 jne .fix
 mov dx,ax
 mov ax,56
 call rnd_ax
 add ax,dx
.fix:
 SHL4 ax
 mov [cs:bx+A_X],ax
 mov ax,[cs:spots+si+2]
 mov [cs:bx+A_CLIP],ax
 SHL4 ax
 mov [cs:bx+A_Q],ax              ; Oberkante
 mov [cs:bx+A_Y],ax
 mov ax,[cs:elapsed]             ; bleibt 40 bis 18 Schritte oben
 mov cl,6
 shr ax,cl
 neg ax
 add ax,48
 mov [cs:bx+A_VX],ax
 ret

; ---- Figuren bewegen: BX = Figur, A_T ist schon weitergezaehlt
; Bild AL oder AL+1, wechselt alle 4 Schritte
; Schritte das andere Bild; AL ist das erste der beiden Bilder.
flip:
 test byte [cs:bx+A_T],4
 jz .a
 inc al
.a:
 mov [cs:bx+A_SPR],al
 ret

; x += vx; frei, wenn links oder rechts hinaus
; ist, gibt den Platz frei und wird unsichtbar (gone). Die Raender
; lassen Platz fuer die Bildbreite, damit nichts abrupt verschwindet.
move_x:
 mov ax,[cs:bx+A_X]
 add ax,[cs:bx+A_VX]
 mov [cs:bx+A_X],ax
 cmp ax,SW*16+16
 jg gone
 cmp ax,-72*16
 jl gone
 ret
gone:
 mov byte [cs:bx+A_TYPE],0
 mov byte [cs:bx+A_SPR],NOSPR
 ret

; y = Q + Schaukeln
; 1/16 Pixel, ganzzahlig tabelliert statt gerechnet. Das Alter,
; halbiert und auf 16 Werte begrenzt, ist die Phase.
bob:
 mov si,[cs:bx+A_T]
 shr si,1
 and si,15
 mov al,[cs:bobtab+si]
 cbw
 add ax,[cs:bx+A_Q]
 mov [cs:bx+A_Y],ax
 ret

; er am Schirm (fall) bis zur Landehoehe DX.
h_fly:
 cmp byte [cs:bx+A_ST],1
 jne .fall
 mov al,SP_FLY0
 call flip
 call bob
 jmp move_x
.fall:
 mov al,SP_FALL0
 mov dx,222*16
; abwaerts fest 44/16 Pixel je Schritt (sanftes Schweben). Unten
; angekommen: Platz frei und ein Schneespritzer an der Landestelle;
; die Versaetze richten den Spritzer unter die jeweilige Figur aus
; (Erfahrungswerte zur Bildgeometrie).
fall:                             ; schwebt am Schirm bis auf Hoehe DX
 call flip
 mov si,[cs:bx+A_T]
 and si,15
 mov al,[cs:bobtab+si]
 cbw
 sar ax,1
 sar ax,1
 add [cs:bx+A_X],ax
 mov ax,[cs:bx+A_Y]
 add ax,44
 mov [cs:bx+A_Y],ax
 cmp ax,dx
 jl .r
 mov ax,[cs:bx+A_X]              ; landet im Schnee
 mov cx,[cs:bx+A_Y]
 add ax,6*16
 add cx,56*16
 cmp byte [cs:bx+A_TYPE],T_FLY
 je .p
 sub ax,9*16
 sub cx,34*16
.p:
 call gone
 mov dl,SP_SPLAT0
 mov dh,3
 jmp effect
.r:
 ret

; eigenem Fall-Bild; die Logik teilt er sich mit h_fly/fall.
h_mini:
 cmp byte [cs:bx+A_ST],1
 jne .fall
 mov al,SP_MINI0
 call flip
 call bob
 jmp move_x
.fall:
 mov al,SP_MINIX0
 mov dx,150*16
 jmp fall

; Schlitten: faehrt die Rodelbahn hinunter; getroffen rollt er als Schneekugel
; Rechnung x*15>>8 ist eine ganzzahlige Geradensteigung (15/256
; Pixel je Pixel) plus Bahnhoehe am linken Rand; die Zahlen sind
; an die gemalte Landschaft angepasst, nicht hergeleitet.
; Getroffen rollt er als Schneekugel weiter (vier Bilder im Kreis).
h_sled:
 mov ax,[cs:bx+A_X]
 mov dx,15
 imul dx
 mov al,ah
 mov ah,dl
 add ax,250*16
 mov [cs:bx+A_Y],ax
 cmp byte [cs:bx+A_ST],1
 jne .roll
 mov al,SP_SLED0
 call flip
 jmp move_x
.roll:
 mov al,[cs:bx+A_T]
 shr al,1
 and al,3
 add al,SP_ROLL0
 mov [cs:bx+A_SPR],al
 jmp move_x

; rechten Rand aus gemessen und steiler (23/256). Getroffen rollt
; er etwas tiefer als die Bahn, damit die Kugel im Schnee liegt.
h_ski:
 mov ax,SW*16
 sub ax,[cs:bx+A_X]
 mov dx,23
 imul dx
 mov al,ah
 mov ah,dl
 add ax,93*16
 mov [cs:bx+A_Y],ax
 cmp byte [cs:bx+A_ST],1
 jne .roll
 mov al,SP_SKI0
 call flip
 jmp move_x
.roll:
 add word [cs:bx+A_Y],10*16
 mov al,[cs:bx+A_T]
 shr al,1
 and al,3
 add al,SP_SROLL0
 mov [cs:bx+A_SPR],al
 jmp move_x

; Versteck: hoch, Zunge zeigen, wieder weg
; hochkommen (5 Pixel je Schritt aus der Abschneidekante heraus),
; oben bleiben (Dauer steht in A_VX, Zunge wechselt alle acht
; Schritte), dann wieder abtauchen und Platz freigeben.
; Getroffen zeigt er das Trefferbild und sinkt zurueck ins Versteck.
h_peek:
 mov cx,[cs:bx+A_T]
 cmp byte [cs:bx+A_ST],1
 jne .hit
 mov al,SP_PEEKA
 test cl,8
 jz .s
 mov al,SP_PEEKB
.s:
 mov [cs:bx+A_SPR],al
 cmp cx,8
 ja .up
 mov ax,cx                       ; 5 Pixel je Schritt
 mov dx,5*16
 mul dx
 jmp .put
.up:
 sub cx,[cs:bx+A_VX]
 jle .r
 mov ax,8
 sub ax,cx
 jle gone
 mov dx,5*16
 mul dx
.put:
 neg ax
 add ax,[cs:bx+A_Q]
 mov [cs:bx+A_Y],ax
.r:
 ret
.hit:
 mov byte [cs:bx+A_SPR],SP_PEEKX
 cmp cx,10
 jb .r
 add word [cs:bx+A_Y],6*16
 mov ax,[cs:bx+A_Y]
 cmp ax,[cs:bx+A_Q]
 jl .r
 jmp gone

; Getroffen schuettelt sie sich erst kurz seitlich, dann zieht sie
; nach oben ab (Grundhoehe sinkt), bis sie oben draussen ist.
h_owl:
 mov si,[cs:bx+A_T]
 cmp byte [cs:bx+A_ST],1
 je .fly
 mov byte [cs:bx+A_SPR],SP_OWL3
 cmp si,10
 jb .shake
 sub word [cs:bx+A_Q],30         ; sie zieht beleidigt nach oben ab
.fly:
 shr si,1
 and si,3
 mov al,[cs:wings+si]
 mov [cs:bx+A_SPR],al
 call bob
 cmp word [cs:bx+A_Y],-50*16
 jl .gone
 jmp move_x
.gone:
 jmp gone
.shake:
 mov ax,3*16
 test si,1
 jz .sh
 neg ax
.sh:
 add [cs:bx+A_X],ax
 ret

; Effekt: A_P = erstes Bild, A_Q = Zahl der Bilder, je 2 Schritte
; Schritte; danach Platz frei. So laufen Spritzer und Ballon-Platzen.
h_eff:
 mov ax,[cs:bx+A_T]
 shr ax,1
 cmp ax,[cs:bx+A_Q]
 jae .g
 add ax,[cs:bx+A_P]
 mov [cs:bx+A_SPR],al
 ret
.g:
 jmp gone

; AX, CX = Ort (1/16), DL = erstes Bild, DH = Zahl. Erhaelt BX.
; platz holen, erstes Bild und Bildzahl merken. BX des Aufrufers
; (die getroffene Figur) bleibt erhalten; kein Platz heisst nur
; kein Effekt, das Spiel laeuft weiter.
effect:
 push bx
 push ax
 push cx
 mov ax,S_EFF
 mov cx,S_BALL-S_EFF
 call free_slot
 pop cx
 pop ax
 jc .r
 mov byte [cs:bx+A_TYPE],T_EFF
 mov [cs:bx+A_X],ax
 mov [cs:bx+A_Y],cx
 mov [cs:bx+A_SPR],dl
 mov al,dl
 xor ah,ah
 mov [cs:bx+A_P],ax
 mov al,dh
 mov [cs:bx+A_Q],ax
.r:
 pop bx
 ret

; Schneeball: von unten in der Mitte im Bogen zum Ziel, wird kleiner
; (Mitte, unten) zum Ziel A_P/A_Q; arctab hebt die Bahn in der Mitte
; an, damit sie wie ein Bogen wirkt, und die Bilder werden kleiner,
; weil der Ball in die Tiefe fliegt. Die Rechnung ist Ziel minus
; Start mal Fortschritt durch FLYT, ganzzahlig mit Vorzeichen.
; Danach steht die Bildmitte auf dem Ziel; abgezogen wird die halbe
; Bildbreite, weil Figuren an ihrer linken oberen Ecke haengen.
h_ball:
 mov cx,[cs:bx+A_T]
 cmp cx,FLYT
 jae .there
 mov ax,cx
 dec ax
 add al,SP_BALL0
 mov [cs:bx+A_SPR],al
 mov ax,[cs:bx+A_P]
 sub ax,SW/2
 imul cx
 mov si,FLYT
 idiv si
 add ax,SW/2
 push ax
 mov ax,[cs:bx+A_Q]
 sub ax,SH
 imul cx
 idiv si
 add ax,SH
 mov si,cx
 mov dl,[cs:arctab+si]
 xor dh,dh
 sub ax,dx
 mov dx,ax
 pop ax
 ; Mitte -> linke obere Ecke
 mov cl,[cs:bx+A_SPR]
 xor ch,ch
 mov si,cx
 shl si,1
 mov si,[cs:sprtab+si]
 mov cl,[cs:si]
 shr cx,1
 sub ax,cx
 sub dx,cx
 SHL4 ax
 SHL4 dx
 mov [cs:bx+A_X],ax
 mov [cs:bx+A_Y],dx
 ret
; Dann Treffer suchen, von vorn nach hinten (naechste Figur zuerst),
; damit ein verdeckter Wichtel nicht hinter einem vorderen zaehlt.
; BP=-2 macht die Trefferflaeche zwei Pixel groesser (gnadenreich),
; beim Schneemann BP=4 kleiner (er ist gross und gibt Bonus), bei
; Laternen BP=-4 groesser (kleines Ziel). Daneben setzt die Serie
; zurueck und markiert die Leiste.
.there:
 call gone
 mov ax,[cs:bx+A_P]
 mov [cs:tgx],ax
 mov ax,[cs:bx+A_Q]
 mov [cs:tgy],ax
 mov ax,[cs:tgx]                 ; Schnee spritzt in jedem Fall
 mov cx,[cs:tgy]
 sub ax,16
 sub cx,15
 SHL4 ax
 SHL4 cx
 mov dl,SP_SPLAT0
 mov dh,3
 call effect
; Was ist getroffen? Von vorn nach hinten.
 mov bx,SLOT(S_MAN-1)
.l:
 cmp byte [cs:bx+A_TYPE],0
 je .n
 cmp byte [cs:bx+A_ST],1
 jne .n
 mov bp,-2                       ; Rand: 2 Pixel daneben zaehlen noch
 call inside
 jnc hit_actor
.n:
 sub bx,ASIZE
 cmp bx,SLOT(S_FAR)
 jae .l
 mov bx,SLOT(S_MAN)
 mov bp,4
 call inside
 jnc hit_man
 mov bx,SLOT(S_LAN)
.lan:
 mov bp,-4
 call inside
 jnc hit_lan
 add bx,ASIZE
 cmp bx,SLOT(S_LAN+5)
 jb .lan
 mov word [cs:serie],0           ; daneben
 or byte [cs:huddirty],8
 ret

; Liegt (tgx, tgy) im Bild der Figur BX (um BP Pixel verkleinert)? CF = 0: ja
; slot_rect liefert Lage und Mass; unsichtbar heisst kein Treffer.
; Verglichen wird der Abstand zur linken/oberen Kante gegen die
; veraenderte Breite/Hoehe; CF=0 bedeutet Treffer.
inside:
 call slot_rect                  ; AX x, DX y, CX w, SI h
 jc .no
 mov di,[cs:tgx]
 sub di,ax
 sub di,bp
 js .no
 sub cx,bp
 sub cx,bp
 cmp di,cx
 jge .no
 mov di,[cs:tgy]
 sub di,dx
 sub di,bp
 js .no
 sub si,bp
 sub si,bp
 cmp di,si
 jge .no
 clc
 ret
.no:
 stc
 ret

; ihr Alter beginnt neu (Fall-/Roll-Ablauf). Eule ist die Ausnahme:
; Serie weg, 25 Punkte Abzug (nie unter null), Minus-Zahl zeigen.
; Sonst Treffer und Serie zaehlen, Bestserie nachfuehren, Punkte
; nach Art aus points holen; ab fuenf in Folge zaehlen sie doppelt
; und die aufsteigende Zahl zeigt den doppelten Wert. Ballon-Arten
; platzen zusaetzlich mit Effekt in ihrer Muetzenfarbe.
hit_actor:
 mov byte [cs:bx+A_ST],2
 mov word [cs:bx+A_T],0
 mov al,[cs:bx+A_TYPE]
 xor ah,ah
 mov si,ax
 cmp al,T_OWL
 jne .good
 mov word [cs:serie],0
 mov ax,[cs:score]
 sub ax,25
 jnc .s
 xor ax,ax
.s:
 mov [cs:score],ax
 or byte [cs:huddirty],9
 mov dl,SP_PMINUS
 call label
 mov si,snd_owl
 jmp play_sound
.good:
 inc word [cs:hits]
 inc word [cs:serie]
 mov ax,[cs:serie]
 cmp ax,[cs:bestserie]
 jbe .bs
 mov [cs:bestserie],ax
.bs:
 mov cl,[cs:points+si]
 xor ch,ch
 mov dl,[cs:plab+si]
 cmp ax,5
 jb .add
 shl cx,1                        ; Serie: doppelte Punkte
 mov dl,[cs:plab2+si]
.add:
 call add_points
 call label
 cmp byte [cs:bx+A_TYPE],T_FLY
 je .pop
 cmp byte [cs:bx+A_TYPE],T_MINI
 je .pop
.snd:
 mov si,snd_hit
 jmp play_sound
.pop:                            ; der Ballon platzt
 push word [cs:bx+A_MAP]
 mov ax,[cs:bx+A_X]
 mov cx,[cs:bx+A_Y]
 mov dl,SP_POP0
 mov dh,2
 call effect
 pop ax
 mov si,snd_pop
 jmp play_sound

; (Bits 1 und 8: Punktestand und Serie/Meldung).
add_points:
 add [cs:score],cx
 or byte [cs:huddirty],9
 ret

; Zahl DL steigt beim Ziel auf. Erhaelt BX.
; seitlich so begrenzt, dass sie ganz im Bild bleibt. BX (getroffene
; Figur) bleibt erhalten, kein freier Platz heisst keine Zahl.
label:
 push bx
 mov ax,S_LABEL
 mov cx,S_FLAKE-S_LABEL
 call free_slot
 jc .r
 mov byte [cs:bx+A_TYPE],T_LABEL
 mov [cs:bx+A_SPR],dl
 mov ax,[cs:tgx]
 sub ax,16
 jns .x
 xor ax,ax
.x:
 cmp ax,SW-44
 jle .x2
 mov ax,SW-44
.x2:
 SHL4 ax
 mov [cs:bx+A_X],ax
 mov ax,[cs:tgy]
 sub ax,26
 jns .y
 xor ax,ax
.y:
 SHL4 ax
 mov [cs:bx+A_Y],ax
.r:
 pop bx
 ret

h_label:
 sub word [cs:bx+A_Y],20
 cmp word [cs:bx+A_T],16
 jb .r
 jmp gone
.r:
 ret

; Schneemann: lueftet den Hut; das erste Mal gibt es 5 Sekunden dazu
; beim ersten Mal fuenf Sekunden Zeit dazu (91 Schritte, gedeckelt
; auf die volle Rundenzeit) samt Bonus-Zahl und -Ton.
hit_man:
 mov word [cs:bx+A_T],0
 mov byte [cs:bx+A_ST],1
 mov si,snd_hit
 cmp byte [cs:manused],0
 jne .s
 mov byte [cs:manused],1
 mov ax,[cs:timeleft]
 add ax,91
 cmp ax,ROUND
 jbe .t
 mov ax,ROUND
.t:
 mov [cs:timeleft],ax
 mov dl,SP_PTIME
 call label
 mov si,snd_bonus
.s:
 jmp play_sound

; sonst ruhig mit gelegentlichem Blinzeln (drei von 64 Schritten
; das zweite Bild, ueber die Spieluhr statt eigenes Alter).
h_man:
 mov al,SP_MAN2
 cmp byte [cs:bx+A_ST],1
 jne .calm
 cmp word [cs:bx+A_T],16
 jb .set
 mov byte [cs:bx+A_ST],0
.calm:
 mov al,SP_MAN0
 mov cx,[cs:clk]
 and cx,63
 cmp cx,3
 jae .set
 inc al
.set:
 mov [cs:bx+A_SPR],al
 ret

; Laterne: ein Treffer zuendet sie an, alle fuenf geben 100 Punkte
; alle, gibt es einmalig 100 Punkte und 54 Schritte Lauflicht;
; waehrenddessen zaehlt ein weiterer Treffer nichts extra.
hit_lan:
 mov si,snd_ball
 cmp word [cs:lanbonus],0
 jne .s
 mov byte [cs:bx+A_ST],1
 mov bx,SLOT(S_LAN)
 mov cx,5
.l:
 cmp byte [cs:bx+A_ST],0
 je .s
 add bx,ASIZE
 loop .l
 mov word [cs:lanbonus],54
 mov cx,100
 call add_points
 mov dl,SP_P100
 call label
 mov si,snd_bonus
.s:
 jmp play_sound

; Titelbild laeuft ein Lauflicht ueber die fuenf (Phase aus der
; Spieluhr plus eigener Platznummer A_P), auf dem Titel langsamer.
h_lan:
 mov al,[cs:bx+A_ST]
 mov cx,[cs:clk]
 shr cx,1
 shr cx,1
 cmp word [cs:lanbonus],0
 jne .chase
 cmp byte [cs:mode],M_TITLE
 jne .set
 shr cx,1
.chase:                          ; Lauflicht
 add cx,[cs:bx+A_P]
 mov al,cl
 and al,1
.set:
 add al,SP_LAN0
 mov [cs:bx+A_SPR],al
 ret

; Viertel der Schaukelkurve plus Grunddrift; unten angekommen
; startet sie oben neu. Ist Schneefall aus, wird sie unsichtbar,
; bleibt aber als Platz bestehen (sofort wieder da beim Einschalten).
h_flake:
 mov al,NOSPR
 cmp byte [cs:snowon],0
 je .set
 mov ax,[cs:bx+A_VY]
 add [cs:bx+A_Y],ax
 mov si,[cs:bx+A_T]
 shr si,1
 and si,15
 mov al,[cs:bobtab+si]
 cbw
 sar ax,1
 sar ax,1
 add ax,[cs:bx+A_VX]
 add [cs:bx+A_X],ax
 cmp word [cs:bx+A_Y],SH*16
 jl .in
 call new_flake
.in:
 mov al,[cs:bx+A_P]
.set:
 mov [cs:bx+A_SPR],al
 ret

; groessere fallen schneller (Tempo waechst mit der Groesse) und
; die Seitendrift liegt leicht nach rechts versetzt (-3..9).
new_flake:
 mov ax,SW
 call rnd_ax
 SHL4 ax
 mov [cs:bx+A_X],ax
 mov word [cs:bx+A_Y],-8*16
 mov ax,3
 call rnd_ax
 mov dx,ax
 add ax,SP_FLAKE0
 mov [cs:bx+A_P],ax
 mov ax,dx                       ; grosse fallen schneller
 SHL4 ax
 add ax,18
 mov [cs:bx+A_VY],ax
 mov ax,13
 call rnd_ax
 sub ax,3
 mov [cs:bx+A_VX],ax
 ret

; eigener Phase A_P, damit die Sterne nicht gleichzeitig blinken.
h_twk:
 mov si,[cs:clk]
 shr si,1
 add si,[cs:bx+A_P]
 and si,31
 mov al,NOSPR
 cmp si,5
 jae .set
 mov al,[cs:twktab+si]
.set:
 mov [cs:bx+A_SPR],al
 ret

; Spieluhr und Platz; h_stat darunter tut nichts (feste Deko).
h_smoke:
 mov ax,[cs:clk]
 SHR4 ax
 add ax,[cs:bx+A_P]
 mov cl,3
 div cl
 mov al,ah
 add al,SP_SMOKE0
 mov [cs:bx+A_SPR],al
h_stat:
 ret

; ---------------------------------------------------------------- Ton
; SI = Folge aus (Teiler, Schritte), 0 = Ende
; Schrittzaehler nullen; abgespielt wird in sound_step je Tick,
; damit nichts blockiert. Ein neuer Ton ersetzt den laufenden.
play_sound:
 cmp byte [cs:soundon],0
 je .r
 mov [cs:sndptr],si
 mov byte [cs:sndt],0
.r:
 ret

; zaehlen. Sonst naechstes Paar (Teiler, Dauer) holen; Teiler 0 ist
; das Ende. Der Teiler geht an den Zeitgeber-Kanal 2 (0xb6, dann
; tiefes und hohes Byte an 0x42), und Port 0x61 schaltet den
; Lautsprecher zu. beeping merkt, ob er gerade an ist.
sound_step:
 cmp word [cs:sndptr],0
 je .r
 cmp byte [cs:sndt],0
 je .next
 dec byte [cs:sndt]
 jnz .r
.next:
 mov si,[cs:sndptr]
 mov bx,[cs:si]
 or bx,bx
 jz sound_off
 mov al,[cs:si+2]
 mov [cs:sndt],al
 add word [cs:sndptr],3
 mov al,0xb6
 out 0x43,al
 mov al,bl
 out 0x42,al
 mov al,bh
 out 0x42,al
 in al,0x61
 or al,3
 out 0x61,al
 mov byte [cs:beeping],1
.r:
 ret

; er von hier eingeschaltet wurde (Bits 0/1 an Port 0x61 loeschen).
sound_off:
 mov word [cs:sndptr],0
 cmp byte [cs:beeping],0
 je .r
 mov byte [cs:beeping],0
 in al,0x61
 and al,0xfc
 out 0x61,al
.r:
 ret

; ---------------------------------------------------------------- Zeichnen
; GState ausserhalb von MSG_VIS_DRAW; CF = 1: kein Fenster
; Das Vis-Objekt erzeugt ihn auf Anfrage (Nachricht 0x2063, Nummer
; aus dem Geruest). Ergebnis 0 heisst kein Fenster, CF=1.
; SI/BP des Aufrufers bleiben erhalten.
begin_direct:
 push si
 push bp
 mov bx,VIS_RES
 KCALL 150
 mov si,VIS_CHUNK
 mov ax,0x2063                   ; MSG_VIS_VUP_CREATE_GSTATE
 mov di,0x8080
 KCALL 169
 mov di,bp
 pop bp
 pop si
 or di,di
 jz .no
 clc
 ret
.no:
 stc
 ret

; DS:SI des Aufrufers wird gerettet, weil begin_direct/win_bounds
; sie veraendern; gs_restore stellt sie am Ende wieder her.
gs_begin:
 cmp word [V_WIN],0
 je .no
 cmp byte [cs:laid],0
 je .no
 mov ax,[V_ODS]
 mov [cs:sv_ods],ax
 mov ax,[V_OSI]
 mov [cs:sv_osi],ax
 call begin_direct
 jc .back
 call win_bounds
 clc
 ret
.back:
 call gs_restore
.no:
 stc
 ret

gs_end:
 mov di,[cs:gstate]
 KCALL 212                       ; GrDestroyState
gs_restore:
 mov ax,[cs:sv_ods]
 mov [V_ODS],ax
 mov ax,[cs:sv_osi]
 mov [V_OSI],ax
 ret

; DI = GState: Ursprung des Fensters auf 0,0; Groesse -> vw, vh
; verschieben, Breite/Hoehe in vw/vh merken, Zustand in gstate.
win_bounds:
 mov [cs:gstate],di
 push di
 KCALL 440                       ; GrGetWinBounds
 pop di
 push ax
 push bx
 push cx
 push dx
 mov si,ax
 or si,bx
 jz .not
 mov dx,ax
 xor cx,cx
 xor ax,ax
 push di
 KCALL 310                       ; GrApplyTranslation
 pop di
.not:
 pop dx
 pop cx
 pop bx
 pop ax
 sub cx,ax
 sub dx,bx
 inc cx
 inc dx
 mov [cs:vw],cx
 mov [cs:vh],dx
 ret

; einfach oder doppelt gross, in der Mitte des Fensters
; beiden Richtungen zweimal ins Fenster passen, sonst einfach.
; Dann zentrieren; ist das Fenster zu niedrig, bleibt oy0 negativ
; und der Himmel wird oben abgeschnitten statt die Leiste zu
; verlieren. laid meldet: Lage ist gueltig, Klicks zaehlen.
layout:
 mov word [cs:scale],1
 mov cx,SW
 mov dx,SH+HUDH
 cmp word [cs:vw],SW*2
 jl .s
 cmp word [cs:vh],(SH+HUDH)*2
 jl .s
 inc word [cs:scale]
 shl cx,1
 shl dx,1
.s:
 mov ax,[cs:vw]
 sub ax,cx
 jns .x
 xor ax,ax
.x:
 shr ax,1
 mov [cs:ox0],ax
 mov ax,[cs:vh]
 sub ax,dx
 js .y                           ; zu niedrig: der Himmel wird abgeschnitten
 shr ax,1
.y:
 mov [cs:oy0],ax
 mov byte [cs:laid],1
 ret

; der Randfarbe fuellen (nur die vorhandenen), dann alle Figuren
; als "so gezeichnet" merken, die ganze Landschaft als ein Rechteck
; zusammensetzen, Leiste komplett und ggf. die Tafel darueber.
; Das ist der langsame Weg fuer Start, Groessenaenderung und Tafel;
; im Spiel malt render nur die Veraenderungen.
paint_all:
 mov byte [cs:full],0
 ; Rand
 mov al,1
 call set_area
 xor ax,ax
 xor bx,bx
 mov cx,[cs:vw]
 mov dx,[cs:oy0]
 or dx,dx
 jle .n1
 call fill_rect
.n1:
 mov cx,[cs:ox0]
 jcxz .n2
 xor ax,ax
 xor bx,bx
 mov dx,[cs:vh]
 call fill_rect
.n2:
 mov ax,SW
 mov bx,0
 call to_screen
 cmp ax,[cs:vw]
 jge .n3
 xor bx,bx
 mov cx,[cs:vw]
 mov dx,[cs:vh]
 call fill_rect
.n3:
 xor ax,ax
 mov bx,SH+HUDH
 call to_screen
 cmp bx,[cs:vh]
 jge .n4
 xor ax,ax
 mov cx,[cs:vw]
 mov dx,[cs:vh]
 call fill_rect
.n4:
 ; alle Figuren gelten als gezeichnet
 mov bx,slots
.l:
 call remember
 add bx,ASIZE
 cmp bx,SLOT(NS)
 jb .l
 xor ax,ax
 xor bx,bx
 mov cx,SW
 mov dx,SH
 call draw_rect
 mov byte [cs:huddirty],0x8f
 call paint_hud
 cmp byte [cs:panelon],0
 je .r
 jmp paint_panel
.r:
 ret

; BX = Figur -> AX = x, DX = y, CX = Breite, SI = Hoehe; CF = 1: unsichtbar
; art.inc, Lage aus 1/16 Pixel in ganze Pixel (vorzeichenrichtig).
; A_CLIP schneidet unten ab (Versteck): Bleibt keine Hoehe uebrig
; oder gibt es kein Bild, meldet CF=1 unsichtbar.
slot_rect:
 mov al,[cs:bx+A_SPR]
 cmp al,NOSPR
 je .no
 xor ah,ah
 shl ax,1
 mov si,ax
 mov si,[cs:sprtab+si]
 xor cx,cx
 mov cl,[cs:si]
 mov al,[cs:si+1]
 xor ah,ah
 mov si,ax
 mov dx,[cs:bx+A_Y]
 SAR4 dx
 mov ax,[cs:bx+A_CLIP]
 sub ax,dx
 jle .no
 cmp ax,si
 jge .full
 mov si,ax
.full:
 mov ax,[cs:bx+A_X]
 SAR4 ax
 clc
 ret
.no:
 stc
 ret

; Figur BX: ihr jetziges Aussehen als gezeichnet merken
; und Spiegelung in einem Wort). Unsichtbar wird als Breite 0
; gemerkt, damit render "war weg" von "war da" unterscheiden kann.
remember:
 call slot_rect
 jnc .v
 xor cx,cx
.v:
 mov [cs:bx+A_OX],ax
 mov [cs:bx+A_OY],dx
 mov [cs:bx+A_OW],cx
 mov [cs:bx+A_OH],si
 mov ax,[cs:bx+A_SPR]            ; und A_MIR
 mov [cs:bx+A_OSPR],ax
 ret

; Alle Figuren, die sich geaendert haben, neu zeichnen
; das jetzige Rechteck/Bild mit dem gemerkten Stand. Gleich heisst
; nichts tun. Neu erschienen oder verschwunden: nur diese Stelle
; zusammensetzen. Bewegt: bei kleinem Abstand ein gemeinsames
; Rechteck ueber alt und neu, bei grossem Sprung beide Stellen
; einzeln (sonst wuerde eine riesige Flaeche neu gemalt). Die
; 40/80-Pixel-Grenze ist ein Erfahrungswert gegenueber MAXR.
; Wichtig: remember vor dem Malen, aber die alten Koordinaten
; vorher auf dem Stapel sichern, weil remember sie ueberschreibt.
render:
 mov bx,slots
.l:
 call slot_rect
 jnc .vis
 cmp word [cs:bx+A_OW],0
 je .n                           ; war und ist unsichtbar
 xor cx,cx
.vis:
 or cx,cx
 jnz .there
 jmp .old
.there:
 cmp word [cs:bx+A_OW],0
 je .new
 mov di,[cs:bx+A_SPR]
 cmp di,[cs:bx+A_OSPR]
 jne .chg
 cmp ax,[cs:bx+A_OX]
 jne .chg
 cmp dx,[cs:bx+A_OY]
 jne .chg
 cmp si,[cs:bx+A_OH]
 je .n
.chg:
 ; weit auseinander: beide Stellen einzeln
 mov di,ax
 sub di,[cs:bx+A_OX]
 add di,40
 cmp di,80
 ja .both
 mov di,dx
 sub di,[cs:bx+A_OY]
 add di,40
 cmp di,80
 ja .both
 ; gemeinsames Rechteck
 add cx,ax                       ; CX, SI = rechts, unten
 add si,dx
 mov di,[cs:bx+A_OX]
 cmp ax,di
 jle .u1
 mov ax,di
.u1:
 add di,[cs:bx+A_OW]
 cmp cx,di
 jge .u2
 mov cx,di
.u2:
 mov di,[cs:bx+A_OY]
 cmp dx,di
 jle .u3
 mov dx,di
.u3:
 add di,[cs:bx+A_OH]
 cmp si,di
 jge .u4
 mov si,di
.u4:
 push bx
 push ax
 push dx
 push cx
 push si
 call remember
 pop dx
 pop cx
 pop bx
 pop ax
 call draw_rect
 pop bx
 jmp .n
.new:
 push bx
 call remember
 call draw_old
 pop bx
 jmp .n
.old:
 push bx
 call .oldpos
 call remember_only
 pop bx
 jmp .n
.both:
 push bx
 call .oldpos
 pop bx
 push bx
 call remember
 call draw_old
 pop bx
.n:
 add bx,ASIZE
 cmp bx,SLOT(NS)
 jae .r
 jmp .l
.r:
 ret
.oldpos:
 push bx
 call draw_old
 pop bx
 ret
remember_only:
 jmp remember

; Gemerktes Rechteck der Figur BX zeichnen
; verschwindet ihr altes Bild unter Landschaft und Nachbarn.
draw_old:
 mov ax,[cs:bx+A_OX]
 mov cx,ax
 add cx,[cs:bx+A_OW]
 mov dx,[cs:bx+A_OY]
 mov si,dx
 add dx,[cs:bx+A_OH]
 mov bx,si

; AX, BX, CX, DX = links, oben, rechts, unten (ausschliesslich) in der
; Landschaft: zuschneiden, die Tafel aussparen, zeichnen
; runden (die 4-Bit-Packung und das Landschaftsformat arbeiten
; paarweise) und die Tafel aussparen: Was ueber, unter, links oder
; rechts von ihr liegt, wird als eigene Streifen gemalt, der Rest
; bleibt der Tafel. Ohne Tafel geht es direkt an tiles.
draw_rect:
 or ax,ax
 jns .c1
 xor ax,ax
.c1:
 or bx,bx
 jns .c2
 xor bx,bx
.c2:
 cmp cx,SW
 jle .c3
 mov cx,SW
.c3:
 cmp dx,SH
 jle .c4
 mov dx,SH
.c4:
 cmp ax,cx
 jge .r
 cmp bx,dx
 jge .r
 and ax,0xfffe
 inc cx
 and cx,0xfffe
 cmp byte [cs:panelon],0
 je tiles
 cmp cx,PX0
 jle tiles
 cmp ax,PX1
 jge tiles
 cmp dx,PY0
 jle tiles
 cmp bx,PY1
 jge tiles
 cmp bx,PY0                      ; darueber
 jge .p1
 push ax
 push cx
 push dx
 mov dx,PY0
 call tiles
 pop dx
 pop cx
 pop ax
 mov bx,PY0
.p1:
 cmp dx,PY1                      ; darunter
 jle .p2
 push ax
 push bx
 push cx
 mov bx,PY1
 call tiles
 pop cx
 pop bx
 pop ax
 mov dx,PY1
.p2:
 cmp ax,PX0                      ; links
 jge .p3
 push bx
 push cx
 push dx
 mov cx,PX0
 call tiles
 pop dx
 pop cx
 pop bx
.p3:
 cmp cx,PX1                      ; rechts
 jle .r
 mov ax,PX1
 jmp tiles
.r:
 ret

; in Stuecken von hoechstens MAXR x MAXR
; zeilenweise von oben links; jede Kachel setzt compose zusammen.
; Die Grenzen stehen in Variablen, weil compose fast alle Register
; braucht und die Schleife sie sonst verlieren wuerde.
tiles:
 mov [cs:tl0],ax
 mov [cs:reg_y],bx
 mov [cs:tl1],cx
 mov [cs:tl2],dx
.row:
 mov ax,[cs:tl2]
 sub ax,[cs:reg_y]
 jle .r
 cmp ax,MAXR
 jle .h
 mov ax,MAXR
.h:
 mov [cs:chh],ax
 mov ax,[cs:tl0]
 mov [cs:reg_x],ax
.col:
 mov ax,[cs:tl1]
 sub ax,[cs:reg_x]
 jle .next
 cmp ax,MAXR
 jle .w
 mov ax,MAXR
.w:
 mov [cs:cw],ax
 call compose
 add word [cs:reg_x],MAXR
 jmp .col
.next:
 add word [cs:reg_y],MAXR
 jmp .row
.r:
 ret

; Ausschnitt reg_x, reg_y, cw x chh zusammensetzen und zeichnen
; jede sichtbare Figur in Platzreihenfolge darueber (hinten nach
; vorn), dann zu 4 Bit packen und mit einem GrDrawBitmap ausgeben.
; Weil nie direkt auf den Bildschirm gemalt und geloescht wird,
; flackert nichts. ES zeigt dabei auf den Speicherblock.
compose:
 push es
 mov es,[cs:gseg]
 cld
 call put_bg
 mov bx,slots
.l:
 cmp byte [cs:bx+A_SPR],NOSPR
 je .n
 call put_slot
.n:
 add bx,ASIZE
 cmp bx,SLOT(NS)
 jb .l
 call pack
 pop es
; Speicherblock, SI auf den Bitmap-Kopf; DI ist der Grafikzustand.
blit:
 mov ax,[cs:reg_x]
 mov bx,[cs:reg_y]
 call to_screen
 mov di,[cs:gstate]
 push ds
 push di
 mov ds,[cs:gseg]
 mov si,O_BMP
 xor dx,dx
 xor cx,cx
 KCALL 326                       ; GrDrawBitmap
 pop di
 pop ds
 ret

; AX, BX: Spielfeld -> Fenster
; zentrierten Ursprung addieren. Rueckweg steht in vis_start_select.
to_screen:
 cmp word [cs:scale],1
 je .s
 shl ax,1
 shl bx,1
.s:
 add ax,[cs:ox0]
 add bx,[cs:oy0]
 ret

; Landschaft in O_COMP auspacken (Format: tools/make_art.py)
; Jede Zeile ist eine Folge von Laeufen (Laenge, Farbpaar fuer
; gerade/ungerade x). Zwei Sprungmarken je Zeile erlauben, bei
; x=208 oder 416 einzusteigen statt jeden Lauf von links zu lesen;
; danach werden Laeufe bis zum Ausschnitt uebersprungen und die
; ueberlappenden als Wortfuellung geschrieben (zwei Pixel je Wort,
; Farbpaar bei ungeradem Start getauscht, Rest als einzelnes Byte).
; BP zaehlt die Zeilen, rowp laeuft durch die Zeilenzeiger.
put_bg:
 mov ax,[cs:reg_x]
 add ax,[cs:cw]
 mov [cs:reg_x1],ax
 mov di,O_COMP
 mov bp,[cs:chh]
 mov si,[cs:reg_y]
 shl si,1
 add si,bgrows
 mov [cs:rowp],si
.row:
 mov si,[cs:rowp]
 add word [cs:rowp],2
 mov si,[cs:si]
 xor ax,ax
 xor dx,dx
 mov al,[cs:si]
 mov dl,[cs:si+1]
 add si,2
 xor bx,bx
 cmp word [cs:reg_x],208
 jb .go
 shl ax,1
 add si,ax
 mov bx,208
 cmp word [cs:reg_x],416
 jb .go
 shl dx,1
 add si,dx
 mov bx,416
.go:
 mov dx,[cs:reg_x]               ; DX = naechstes x, BX = Ende des Laufs
 xor cx,cx
.skip:
 mov cl,[cs:si]
 add bx,cx
 cmp bx,dx
 ja .draw
 add si,2
 jmp .skip
.draw:
 mov al,[cs:si+1]
 add si,2
 mov cx,bx
 cmp cx,[cs:reg_x1]
 jbe .c
 mov cx,[cs:reg_x1]
.c:
 sub cx,dx
 mov ah,al
 and ah,15                       ; Farbe fuer ungerade x
 SHR4 al                         ; ... fuer gerade
 test dl,1
 jz .even
 xchg al,ah
.even:
 add dx,cx
 shr cx,1
 rep stosw
 jnc .ok
 stosb
.ok:
 cmp dx,[cs:reg_x1]
 jae .end
 mov cl,[cs:si]
 xor ch,ch
 add bx,cx
 jmp .draw
.end:
 dec bp
 jnz .row
 ret

; Figur BX in O_COMP, auf den Ausschnitt zugeschnitten. ES = Speicherblock
; Erst Lage relativ zur Kachel pruefen (ganz draussen: fertig).
; Dann Bildzeile fuer Zeile: Jede Zeile ist eine Laufliste, ein Byte
; je Lauf (untere Haelfte Laenge-1, obere Haelfte Farbe). Zeilen
; ueber der Kachel werden nur uebersprungen. Durchsichtige Laeufe
; (TRANSP) lassen den Untergrund stehen, andere Farben laufen durch
; die Farbtabelle der Figur (Muetzenfarbe). Bei Spiegelung wird die
; Laufposition von rechts gemessen. Links/rechts wird der Lauf auf
; die Kachelbreite begrenzt, geschrieben wird mit rep stosb.
; Alle Schleifenwerte stehen in Variablen, weil die Register fuer
; die innere Lauf-Schleife gebraucht werden.
put_slot:
 call slot_rect
 jc .no
 sub ax,[cs:reg_x]
 cmp ax,[cs:cw]
 jge .no
 mov di,ax
 add di,cx
 jle .no
 sub dx,[cs:reg_y]
 cmp dx,[cs:chh]
 jge .no
 mov di,dx
 add di,si
 jg .do
.no:
 ret
.do:
 mov [cs:sx],ax
 mov [cs:sy],dx
 mov [cs:swid],cx
 mov [cs:srows],si
 push bx
 mov al,[cs:bx+A_MIR]
 mov [cs:mirror],al
 mov ax,[cs:bx+A_MAP]
 mov [cs:rmap],ax
 mov al,[cs:bx+A_SPR]
 xor ah,ah
 mov si,ax
 shl si,1
 mov si,[cs:sprtab+si]
 add si,2
.row:
 mov dx,[cs:sy]
 cmp dx,[cs:chh]
 jge .done
 xor cx,cx
 mov cl,[cs:si]
 inc si
 or dx,dx
 jns .draw
 add si,cx                       ; Zeile liegt darueber
 jmp .nextrow
.draw:
 jcxz .nextrow
 mov [cs:runs],cx
 mov ax,dx
 mul word [cs:cw]
 mov [cs:rowbase],ax
 xor bp,bp                       ; BP = Stelle in der Bildzeile
.run:
 mov al,[cs:si]
 inc si
 mov cl,al
 and cx,15
 inc cx
 mov di,bp
 add bp,cx
 xor bx,bx
 mov bl,al
 SHR4 bl
 cmp bl,TRANSP
 je .nx
 add bx,[cs:rmap]
 mov al,[cs:bx]
 cmp byte [cs:mirror],0
 je .f
 mov di,[cs:swid]
 sub di,bp
.f:
 add di,[cs:sx]
 mov dx,di
 add dx,cx
 or di,di
 jns .a
 xor di,di
.a:
 cmp dx,[cs:cw]
 jle .b
 mov dx,[cs:cw]
.b:
 mov cx,dx
 sub cx,di
 jle .nx
 add di,[cs:rowbase]
 rep stosb
.nx:
 dec word [cs:runs]
 jnz .run
.nextrow:
 inc word [cs:sy]
 dec word [cs:srows]
 jnz .row
.done:
 pop bx
 ret

; O_COMP -> 4-Bit-Bitmap bei O_BMP, ein- oder zweifach
; Breite/Hoehe (bei 2x verdoppelt) und Formatwort, dann je zwei
; Pixel ein Byte (erstes Pixel in der oberen Haelfte). Bei 2x wird
; jedes Pixel verdoppelt (beide Haelften gleich) und die fertige
; Zeile noch einmal kopiert: doppelt breit und doppelt hoch ohne
; eigene Skalier-Logik. DS zeigt dabei auf den Speicherblock.
pack:
 push ds
 push bp
 push es
 pop ds
 mov di,O_BMP
 mov ax,[cs:cw]
 mul word [cs:scale]
 stosw
 mov ax,[cs:chh]
 mul word [cs:scale]
 stosw
 mov ax,0x0100                   ; unkomprimiert, BMF_4BIT
 stosw
 mov si,O_COMP
 mov dx,[cs:chh]
 mov cl,4
 cmp word [cs:scale],1
 jne .double
.row:
 mov bp,[cs:cw]
 shr bp,1
.px:
 lodsw
 shl al,cl
 or al,ah
 stosb
 dec bp
 jnz .px
 dec dx
 jnz .row
 jmp .r
.double:
 push di
 mov bp,[cs:cw]
.dpx:
 lodsb
 mov ah,al
 shl al,cl
 or al,ah
 stosb
 dec bp
 jnz .dpx
 pop bx
 push si
 mov si,bx
 mov cx,[cs:cw]
 rep movsb
 pop si
 mov cl,4
 dec dx
 jnz .double
.r:
 pop bp
 pop ds
 ret

; Bild AL einzeln auf Farbe AH bei CX, DX (Spielfeld, auch Leiste und Tafel)
; Schein-Figur tmpslot traegt Bild und Lage, die Kachel wird erst
; mit der Grundfarbe gefuellt, dann kommt das Bild darueber, dann
; packen und ausgeben wie eine normale Kachel. So teilen sich
; Symbole denselben Weg wie Spielfiguren, ohne Platz zu belegen.
icon:
 mov bx,tmpslot
 mov [cs:bx+A_SPR],al
 mov [cs:reg_x],cx
 mov [cs:reg_y],dx
 mov al,ah
 push ax
 SHL4 cx
 SHL4 dx
 mov [cs:bx+A_X],cx
 mov [cs:bx+A_Y],dx
 call slot_rect
 mov [cs:cw],cx
 mov [cs:chh],si
 mov ax,cx
 mul si
 mov cx,ax
 pop ax
 push es
 mov es,[cs:gseg]
 cld
 xor di,di
 rep stosb
 call put_slot
 call pack
 pop es
 jmp blit

; erhalten; die Nummern stehen jeweils als Kommentar am KCALL.
; box rechnet ein Landschafts-Rechteck in Fenster-Koordinaten um
; (beide Ecken ueber to_screen, Stapel haelt die Zwischenschritte).
; ---- GEOS-Aufrufe, die DI (GState) erhalten
set_area:
 push di
 xor ah,ah
 KCALL 355                       ; GrSetAreaColor
 pop di
 ret
set_text_color:
 mov di,[cs:gstate]
 push di
 xor ah,ah
 KCALL 359                       ; GrSetTextColor
 pop di
 ret
fill_rect:
 push di
 KCALL 336                       ; GrFillRect
 pop di
 ret

; Rechteck in Farbe [col], Spielfeld-Koordinaten AX, BX, CX, DX
box:
 push cx
 push dx
 push ax
 push bx
 mov al,[cs:col]
 mov di,[cs:gstate]
 call set_area
 pop bx
 pop ax
 call to_screen
 mov si,ax
 mov dx,bx
 pop bx
 pop ax
 push dx
 call to_screen
 mov cx,ax
 mov ax,si
 mov dx,bx
 pop bx
 jmp fill_rect

; Berkeley 12 (doppelt: 24)
; Alle Leisten- und Tafeltexte benutzen diese eine Groesse, darum
; genuegt eine Breitentabelle (bw12) zum Zentrieren.
font12:
 mov ax,12
 mul word [cs:scale]
 mov dx,ax
 xor ah,ah
 mov cx,FONT_UI
 mov di,[cs:gstate]
 push di
 KCALL 366                       ; GrSetFont
 pop di
 push di
 xor al,al
 mov ah,0xff
 KCALL 362                       ; GrSetTextStyle
 pop di
 ret

; buf bei AX, BX (Spielfeld)
; Laenge steht in blen, DS wechselt kurz auf CS (Puffer liegt dort).
text:
 call to_screen
text_abs:
 mov cx,[cs:blen]
 jcxz .r
 mov si,buf
 mov di,[cs:gstate]
 push ds
 push cs
 pop ds
 KCALL 330                       ; GrDrawText
 pop ds
.r:
 ret

; buf in der Mitte der Tafel, BX = y in der Tafel
; summieren, bei 2x verdoppeln, halbe Breite vom Mittelpunkt
; abziehen und zeichnen. Wie info_center, aber fuer die Tafel.
center:
 add bx,PY0
 mov ax,(PX0+PX1)/2
; ... oder um AX herum, BX = y im Spielfeld
center_at:
 call to_screen
 push ax
 push bx
 xor dx,dx
 xor si,si
.w:
 cmp si,[cs:blen]
 jae .e
 mov bl,[cs:buf+si]
 xor bh,bh
 sub bx,0x20
 mov al,[cs:bw12+bx]
 xor ah,ah
 add dx,ax
 inc si
 jmp .w
.e:
 mov ax,dx
 mul word [cs:scale]
 shr ax,1
 mov cx,ax
 pop bx
 pop ax
 sub ax,cx
 jmp text_abs

; Zahl), dann in einem Zug gezeichnet; so braucht kein Aufrufer
; eigene Puffer oder Laengen zu verwalten.
; ---- Textpuffer
buf_reset:
 mov word [cs:blen],0
 ret
; SI = Text mit 0 am Ende: anhaengen
buf_z:
 mov al,[cs:si]
 or al,al
 jz .r
 inc si
 mov bx,[cs:blen]
 mov [cs:buf+bx],al
 inc word [cs:blen]
 jmp buf_z
.r:
 ret
; den Stapel legen (sie entstehen rueckwaerts) und dann in richtiger
; Reihenfolge als Ziffern ausgeben. Null ergibt eine "0".
buf_num:
 xor cx,cx
 mov bx,10
.div:
 xor dx,dx
 div bx
 push dx
 inc cx
 or ax,ax
 jnz .div
.out:
 pop ax
 add al,'0'
 mov bx,[cs:blen]
 mov [cs:buf+bx],al
 inc word [cs:blen]
 loop .out
 ret
buf_new:                          ; leeren und Text SI hinein
 call buf_reset
 jmp buf_z

; spart bei jedem Tick fast die ganze Leiste. BOX ist die Kurzform
; fuer ein farbiges Rechteck in Landschafts-Koordinaten.
; Alle Positionen und Farben hier sind Gestaltungs-Erfahrungswerte.
; ---------------------------------------------------------------- Leiste
; huddirty: 1 Punkte, 2 Zeit, 4 Schneebaelle, 8 Serie/Mitteilung, 0x80 alles
%define HB 1                      ; dunkelblau
%macro BOX 5
 mov byte [cs:col],%5
 mov ax,%1
 mov bx,%2
 mov cx,%3
 mov dx,%4
 call box
%endmacro

; und der leere Zeitbalken-Rahmen. Dann die gemeldeten Teile:
; Punktestand (Feld erst loeschen, sonst bleiben alte Ziffern),
; Zeitbalken (Breite proportional zur Restzeit, nur bei Aenderung
; neu, Farbe gruen/gelb/rot nach Rest), Schneeball-Vorrat als
; Bildchen oder leerer Punkt und rechts Serie bzw. Kurzmeldung.
; Am Ende huddirty loeschen: alles Gemeldete ist gemalt.
paint_hud:
 cmp byte [cs:huddirty],0
 jne .do
 ret
.do:
 call font12
 test byte [cs:huddirty],0x80
 jz .parts
 BOX 0,SH,SW,SH+HUDH,HB
 BOX 0,SH,SW,SH+3,15
 BOX 0,SH+3,SW,SH+4,11
 mov al,14
 call set_text_color
 mov si,t_points
 call buf_new
 mov ax,12
 mov bx,SH+12
 call text
 mov si,t_time
 call buf_new
 mov ax,146
 mov bx,SH+12
 call text
 BOX 186,SH+12,310,SH+28,15
 BOX 187,SH+13,309,SH+27,0
 mov word [cs:barw],0
.parts:
 test byte [cs:huddirty],1
 jz .time
 BOX 72,SH+10,140,SH+30,HB
 mov al,15
 call set_text_color
 call buf_reset
 mov ax,[cs:score]
 call buf_num
 mov ax,72
 mov bx,SH+12
 call text
.time:
 test byte [cs:huddirty],2
 jz .balls
 mov ax,[cs:timeleft]
 mov cx,120
 mul cx
 mov cx,ROUND
 div cx
 cmp ax,[cs:barw]
 je .balls
 mov [cs:barw],ax
 add ax,188
 push ax
 mov cx,308                      ; verbrauchte Zeit schwarz
 mov bx,SH+14
 mov dx,SH+26
 mov byte [cs:col],0
 cmp ax,cx
 jae .full
 call box
.full:
 pop cx
 mov al,10                       ; gruen, gelb, rot
 cmp cx,188+40
 ja .bc
 mov al,14
 cmp cx,188+16
 ja .bc
 mov al,12
.bc:
 mov [cs:col],al
 mov ax,188
 mov bx,SH+14
 mov dx,SH+26
 cmp cx,ax
 jbe .balls
 call box
.balls:
 test byte [cs:huddirty],4
 jz .msg
 xor cx,cx
.b:
 push cx
 mov ax,20
 mul cx
 add ax,324
 mov cx,ax
 mov dx,SH+11
 pop ax
 push ax
 cmp ax,[cs:ammo]
 jae .empty
 mov ah,HB
 mov al,SP_BALL2
 call icon
 jmp .bn
.empty:
 mov ax,cx                       ; leerer Platz: ein Punkt
 mov bx,dx
 add cx,18
 add dx,18
 mov byte [cs:col],HB
 push ax
 push bx
 call box
 pop bx
 pop ax
 add ax,7
 add bx,7
 mov cx,ax
 mov dx,bx
 add cx,4
 add dx,4
 mov byte [cs:col],9
 call box
.bn:
 pop cx
 inc cx
 cmp cx,NBALLS
 jb .b
.msg:
 test byte [cs:huddirty],8
 jz .r
 BOX 452,SH+10,SW,SH+30,HB
 mov al,11
 cmp word [cs:msgt],0
 je .serie
 call set_text_color
 mov si,[cs:msgptr]
 call buf_new
 jmp .show
.serie:
 mov ax,[cs:serie]
 cmp ax,2
 jb .r
 mov al,11
 cmp word [cs:serie],4
 jb .sc
 mov al,10                       ; der naechste Treffer zaehlt doppelt
.sc:
 call set_text_color
 mov si,t_serie
 call buf_new
 mov ax,[cs:serie]
 call buf_num
 cmp word [cs:serie],4
 jb .show
 mov si,t_double
 call buf_z
.show:
 mov ax,456
 mov bx,SH+12
 call text
.r:
 mov byte [cs:huddirty],0
 ret

; ---------------------------------------------------------------- Tafel
%macro LINE12 3                   ; y, Farbe, Text
 mov al,%2
 call set_text_color
 mov si,%3
 call buf_new
 mov bx,%1
 call center
%endmacro

; Schneehaube), dann je nach Zustand Pause, Spielende oder Titel.
; Der Titel zeigt vier Beispiel-Figuren mit ihren Punkten aus der
; icons-Tabelle, die Anleitung und die Bestenliste.
paint_panel:
 ; Holzschild mit Schneehaube
 BOX PX0,PY0,PX1,PY1,0
 BOX PX0+1,PY0+1,PX1-1,PY1-1,6
 BOX PX0+1,PY0+1,PX0+3,PY1-1,14
 BOX PX0+3,PY1-4,PX1-1,PY1-1,4
 mov cx,3                         ; Bretterfugen
.b:
 push cx
 mov ax,55
 mul cx
 mov bx,ax
 add bx,PY0
 mov dx,bx
 inc dx
 mov ax,PX0+3
 mov cx,PX1-1
 mov byte [cs:col],4
 call box
 pop cx
 loop .b
 BOX PX0,PY0,PX1,PY0+7,15
 BOX PX0,PY0+7,PX1,PY0+8,11
 BOX PX0+20,PY0+7,PX0+70,PY0+10,15
 BOX PX0+190,PY0+7,PX0+260,PY0+10,15
 call font12
 cmp byte [cs:mode],M_PAUSE
 jne .n
 LINE12 86,14,t_pause
 LINE12 112,15,t_pause2
 ret
.n:
 cmp byte [cs:mode],M_OVER
 jne .title
 jmp panel_over
.title:
 LINE12 13,15,t_a1
 LINE12 28,15,t_a2
 xor si,si                        ; vier Figuren mit Punkten
.ic:
 push si
 mov al,[cs:icons+si]
 mov ah,6
 mov cx,[cs:icons+si+2]
 mov dx,PY0+46
 call icon
 mov al,14
 call set_text_color
 pop si
 push si
 mov ax,[cs:icons+si+4]
 push ax
 mov si,[cs:icons+si+6]
 call buf_new
 pop ax
 mov bx,PY0+102
 call center_at
 pop si
 add si,8
 cmp si,32
 jb .ic
 LINE12 119,15,t_a3
 LINE12 134,15,t_a4
 LINE12 153,14,t_best
 call score_list
 LINE12 199,14,t_a5
 ret

; die fuenf besten Punktzahlen, beste zuerst
; Nullen am Ende weglassen und den letzten Abstand wieder kuerzen.
; Ganz leer steht dort der "niemand"-Text.
score_list:
 mov al,15
 call set_text_color
 call buf_reset
 cmp word [cs:scores],0
 jne .some
 mov si,t_none
 call buf_z
 jmp .out
.some:
 xor si,si
.l:
 cmp word [cs:scores+si],0
 je .trim
 push si
 mov ax,[cs:scores+si]
 call buf_num
 mov si,t_gap
 call buf_z
 pop si
 inc si
 inc si
 cmp si,10
 jb .l
.trim:
 sub word [cs:blen],3            ; letzter Abstand
.out:
 mov bx,169
 jmp center

; die Punktzahl erreicht), Punkte, Trefferquote in Worten, beste
; Serie, ggf. Rekord/Platz und wieder die Bestenliste.
panel_over:
 LINE12 16,14,t_over
 ; Rang nach Punkten
 mov si,ranks
.rk:
 mov ax,[cs:si]
 cmp [cs:score],ax
 jae .have
 add si,4
 jmp .rk
.have:
 mov si,[cs:si+2]
 push si
 mov al,15
 call set_text_color
 pop si
 call buf_new
 mov bx,36
 call center
 mov si,t_points
 call buf_new
 mov si,t_sp
 call buf_z
 mov ax,[cs:score]
 call buf_num
 mov bx,62
 call center
 mov si,t_hits
 call buf_new
 mov ax,[cs:hits]
 call buf_num
 mov si,t_of
 call buf_z
 mov ax,[cs:thrown]
 call buf_num
 mov si,t_balls
 call buf_z
 mov bx,80
 call center
 mov si,t_bserie
 call buf_new
 mov ax,[cs:bestserie]
 call buf_num
 mov bx,98
 call center
 mov al,[cs:place]
 or al,al
 jz .list
 cmp al,1
 jne .pl
 LINE12 122,11,t_record
 jmp .list
.pl:
 mov al,11
 call set_text_color
 mov si,t_place
 call buf_new
 mov al,[cs:place]
 xor ah,ah
 call buf_num
 mov si,t_place2
 call buf_z
 mov bx,122
 call center
.list:
 LINE12 153,14,t_best
 call score_list
 LINE12 199,14,t_again
 ret

; ---------------------------------------------------------------- Datei
; STATE\WICHTEL.SAV: 'WW', fuenf Punktzahlen, Schneefall, Ton
%define SAVELEN 14
; die beiden KCALL-Nummern sind die Datei-Aufrufe des Geruests.
; Fehler werden hier nicht ausgewertet: load/save pruefen ihre
; eigenen Aufrufe und lassen die Werte sonst einfach stehen.
goto_state:
 mov ax,0
 KCALL 76
 mov bx,0
 mov dx,statedir
 KCALL 51                        ; FileSetCurrentPath
 ret

; lesen, schliessen und nur bei Kennung 'WW' uebernehmen (fuenf
; Punktzahlen, Schneefall, Ton; je nur Bit 0). Fehlt die Datei
; oder stimmt die Kennung nicht, bleiben die Vorgabewerte.
; DS zeigt waehrenddessen auf CS, weil Puffer und Werte dort liegen.
load_scores:
 push ds
 push cs
 pop ds
 mov word [savebuf],0
 call goto_state
 mov al,0xc0
 mov dx,savename
 KCALL 52                        ; FileOpen
 jc .out
 push ax
 mov bx,ax
 mov al,0
 mov cx,SAVELEN
 mov dx,savebuf
 KCALL 58                        ; FileRead
 pop bx
 mov ax,0
 KCALL 54                        ; FileClose
 cmp word [savebuf],'WW'
 jne .out
 xor bx,bx
.b:
 mov ax,[savebuf+2+bx]
 mov [scores+bx],ax
 inc bx
 inc bx
 cmp bx,10
 jb .b
 mov al,[savebuf+12]
 and al,1
 mov [snowon],al
 mov al,[savebuf+13]
 and al,1
 mov [soundon],al
.out:
 pop ds
 ret

; fuellen und die Datei neu anlegen/ueberschreiben. Schlaegt das
; anlegen fehl, bleibt es beim alten Stand; das Spiel haengt nicht
; an der Datei.
save_scores:
 push ds
 push cs
 pop ds
 call goto_state
 mov word [savebuf],'WW'
 xor bx,bx
.b:
 mov ax,[scores+bx]
 mov [savebuf+2+bx],ax
 inc bx
 inc bx
 cmp bx,10
 jb .b
 mov al,[snowon]
 mov [savebuf+12],al
 mov al,[soundon]
 mov [savebuf+13],al
 mov ah,1
 mov al,0xc1
 mov cx,0
 mov dx,savename
 KCALL 53                        ; FileCreate
 jc .out
 push ax
 mov bx,ax
 mov cx,SAVELEN
 mov ax,0
 mov dx,savebuf
 KCALL 59                        ; FileWrite
 pop bx
 mov ax,0
 KCALL 54                        ; FileClose
.out:
 pop ds
 ret

; Umlaute als GEOS-Zeichen in den Bytes. Darunter die Spieltabellen:
; handlers (Art -> Behandler), spawntab (Nachschub-Gewichtung),
; points/plab (Punkte und Zahlenbilder, einfach und doppelt),
; spots (Verstecke), bobtab/arctab (Bewegungskurven), wings/twktab
; (Bildfolgen), maps (vier Muetzen-Farbtabellen) und statics (feste
; Figuren). Punkte, Schwellen und Gewichte sind Balance-Werte.
; ---------------------------------------------------------------- Daten
statedir: db 'STATE',0
%ifdef LANG_EN
savename: db 'WICHTEEN.SAV',0
t_points: db 'Score:',0
t_time:   db 'Time',0
t_serie:  db 'Series ',0
t_double: db ': double!',0
t_son:    db 'Sound on',0
t_soff:   db 'Sound off',0
t_reload: db 'Making snowballs',0xC9,0
t_pause:  db 'Pause',0
t_pause2: db 'Click or P: go on',0
t_a1:     db 'Cheeky gnomes tease the village.',0
t_a2:     db 'Throw snowballs at them!',0
t_a3:     db 'Click: throw   Space: new snowballs',0
t_a4:     db 'From five hits in a row: double score',0
t_a5:     db 'Click to start',0
t_best:   db 'High scores',0
t_none:   db 'nobody yet',0
t_over:   db "Time's up!",0
t_hits:   db 'Hits: ',0
t_of:     db ' with ',0
t_balls:  db ' snowballs',0
t_bserie: db 'Best series: ',0
t_record: db 'New record!',0
t_place:  db 'Number ',0
t_place2: db ' in the high scores',0
t_again:  db 'Click: play again',0
r0:       db 'Rank: Snowflake',0
r1:       db 'Rank: Snowball apprentice',0
r2:       db 'Rank: Village guard',0
r3:       db 'Rank: Gnome tamer',0
r4:       db 'Rank: Snow king',0
%else
savename: db 'WICHTEL.SAV',0
t_points: db 'Punkte:',0
t_time:   db 'Zeit',0
t_serie:  db 'Serie ',0
t_double: db ': doppelt!',0
t_son:    db 'Ton an',0
t_soff:   db 'Ton aus',0
t_reload: db 'Neue Schneeb',0x8A,'lle',0xC9,0
t_pause:  db 'Pause',0
t_pause2: db 'Klick oder P: weiter',0
t_a1:     db 'Freche Wichtel necken das Dorf.',0
t_a2:     db 'Wirf mit Schneeb',0x8A,'llen zur',0x9F,'ck!',0
t_a3:     db 'Klick: werfen   Leertaste: nachf',0x9F,'llen',0
t_a4:     db 'Ab f',0x9F,'nf Treffern in Folge: doppelt!',0
t_a5:     db 'Klick startet das Spiel',0
t_best:   db 'Bestenliste',0
t_none:   db 'noch niemand',0
t_over:   db 'Die Zeit ist um!',0
t_hits:   db 'Treffer: ',0
t_of:     db ' mit ',0
t_balls:  db ' Schneeb',0x8A,'llen',0
t_bserie: db 'Beste Serie: ',0
t_record: db 'Neuer Rekord!',0
t_place:  db 'Platz ',0
t_place2: db ' in der Bestenliste',0
t_again:  db 'Klick: noch einmal',0
r0:       db 'Rang: Schneeflocke',0
r1:       db 'Rang: Schneeball-Lehrling',0
r2:       db 'Rang: Dorfwache',0
r3:       db 'Rang: Wichtelb',0x8A,'ndiger',0
r4:       db 'Rang: Schneek',0x9A,'nig',0
%endif
t_sp:     db ' ',0
t_gap:    db '   ',0
l10:      db '10 / 25',0
l15:      db '15',0
l20:      db '20',0
lminus:   db '-25',0
ranks:    dw 1000,r4, 650,r3, 350,r2, 120,r1, 0,r0
; Titeltafel: Bild, x, Mitte der Punkte, Punkte
icons:
 dw SP_MINI0,PX0+28,PX0+41,l10
 dw SP_SLED0,PX0+80,PX0+115,l15
 dw SP_PEEKA,PX0+170,PX0+192,l20
 dw SP_OWL1,PX0+238,PX0+268,lminus

handlers:
 dw h_stat,h_fly,h_mini,h_sled,h_ski,h_peek,h_owl,h_eff,h_ball,h_label
 dw h_flake,h_twk,h_smoke,h_lan,h_man,h_stat
spawntab: db T_FLY,T_FLY,T_FLY,T_FLY,T_MINI,T_MINI,T_SLED,T_SLED
          db T_SKI,T_SKI,T_PEEK,T_PEEK,T_PEEK,T_PEEK,T_OWL,T_OWL
points:   db 0,10,25,15,25,20
plab:     db 0,SP_P10,SP_P25,SP_P15,SP_P25,SP_P20
plab2:    db 0,SP_P20,SP_P50,SP_P30,SP_P50,SP_P40
; Verstecke: x, Oberkante (Schornsteine, Fass, Schneemauer, Geschenk)
spots:    dw 128,166, 425,160, 18,243, 262,262, 498,252
bobtab:   db 0,18,34,44,48,44,34,18,0,-18,-34,-44,-48,-44,-34,-18
arctab:   db 0,14,22,24,20,10,0
wings:    db SP_OWL0,SP_OWL1,SP_OWL2,SP_OWL1
twktab:   db SP_TWK0,SP_TWK1,SP_TWK2,SP_TWK1,SP_TWK0
; Farbtabellen: 4 = Muetze, 5 = Ballon und Schirm
maps:     db 0,1,2,3,4,12,6,7,8,9,10,11,12,13,14,15
          db 0,1,2,3,2,14,6,7,8,9,10,11,12,13,14,15
          db 0,1,2,3,1,10,6,7,8,9,10,11,12,13,14,15
          db 0,1,2,3,5,11,6,7,8,9,10,11,12,13,14,15
identity: db 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
; feste Figuren: Platz, Art, Bild, P; x, y
%macro ST 6
 db %1,%2,%3,%4
 dw %5,%6
%endmacro
statics:
 ST 0,T_TWK,NOSPR,0,  60,22
 ST 1,T_TWK,NOSPR,9,  306,16
 ST 2,T_TWK,NOSPR,17, 440,40
 ST 3,T_TWK,NOSPR,25, 160,52
 ST 4,T_SMOKE,SP_SMOKE0,0, 137,134
 ST 5,T_SMOKE,SP_SMOKE0,1, 434,128
 ST S_LAN,  T_LAN,SP_LAN0,0, 249,205
 ST S_LAN+1,T_LAN,SP_LAN0,1, 272,212
 ST S_LAN+2,T_LAN,SP_LAN0,2, 295,215
 ST S_LAN+3,T_LAN,SP_LAN0,3, 318,212
 ST S_LAN+4,T_LAN,SP_LAN0,4, 341,205
 ST S_MAN,  T_MAN,SP_MAN0,0, 190,264
 ST S_MAN+1,T_STAT,SP_FIRA,0, 546,206
 ST S_MAN+2,T_STAT,SP_FIRB,0, -34,232
 ST S_LOGO,  T_STAT,SP_LOGO0,0, 152,16
 ST S_LOGO+1,T_STAT,SP_LOGO1,0, 312,16
 db NOSPR

; Frequenz in den Zeitgeber-Teiler um, dw 0 beendet jede Folge.
; Die Melodien selbst sind Gestaltungs-Erfahrungswerte.
; Toene: Teiler 1193182/f, Schritte zu 1/18 s
%macro TON 2
 dw 1193182/%1
 db %2
%endmacro
snd_throw: TON 700,1
 TON 500,1
 dw 0
snd_ball: TON 330,1
 dw 0
snd_hit: TON 880,1
 TON 1320,1
 dw 0
snd_pop: TON 1800,1
 TON 990,1
 TON 1480,1
 dw 0
snd_owl: TON 440,2
 TON 330,3
 dw 0
snd_bonus: TON 784,1
 TON 988,1
 TON 1175,1
 TON 1568,3
 dw 0
snd_start: TON 523,2
 TON 784,2
 TON 659,2
 TON 1047,4
 dw 0
snd_over: TON 784,3
 TON 698,3
 TON 587,3
 TON 523,6
 dw 0
snd_record: TON 784,2
 TON 784,1
 TON 988,2
 TON 1175,2
 TON 988,2
 TON 1568,6
 dw 0

; ist gleichgueltig, weil alles ueber Marken angesprochen wird.
%include "art.inc"
%include "berkwidth.inc"
%include "logo.inc"

; running, panelon, full), Einstellungen, Spielzaehler, Fensterlage
; und die Kratzwerte der Zeichen-Schleifen (reg_*, cw/chh, sx/sy
; und Freunde), die Register ueber Aufrufe hinweg ersetzen.
; slots ist das Figurenfeld; tmpslot die Schein-Figur fuer icon,
; mit Farbtabelle identity und grosser Abschneidehoehe vorbelegt.
; Die Anfangswerte sind der Titel-Zustand vor dem ersten Tick.
; ---------------------------------------------------------------- Variablen
var_start:
inited:   db 0
laid:     db 0
running:  db 0                    ; der Tick laeuft
mode:     db M_TITLE
panelon:  db 1
full:     db 0                    ; alles neu zeichnen
snowon:   db 1
soundon:  db 1
beeping:  db 0
sndt:     db 0
huddirty: db 0
manused:  db 0
place:    db 0
mirror:   db 0
col:      db 0
          db 0
sndptr:   dw 0
steps:    dw 0
clk:      dw 0
biost:    dw 0
overt:    dw 0
elapsed:  dw 0
timeleft: dw ROUND
spawnt:   dw 4
reloadt:  dw 0
ammo:     dw NBALLS
thrown:   dw 0
hits:     dw 0
serie:    dw 0
bestserie: dw 0
score:    dw 0
lanbonus: dw 0
msgptr:   dw 0
msgt:     dw 0
barw:     dw 0
tgx:      dw 0
tgy:      dw 0
seed:     dw 1
gseg:     dw 0
gstate:   dw 0
sv_ods:   dw 0
sv_osi:   dw 0
vw:       dw 0
vh:       dw 0
ox0:      dw 0
oy0:      dw 0
scale:    dw 1
tl0:      dw 0
tl1:      dw 0
tl2:      dw 0
reg_x:    dw 0
reg_y:    dw 0
reg_x1:   dw 0
cw:       dw 0
chh:      dw 0
rowp:     dw 0
sx:       dw 0
sy:       dw 0
swid:     dw 0
srows:    dw 0
runs:     dw 0
rowbase:  dw 0
rmap:     dw identity
blen:     dw 0
scores:   times 5 dw 0
savebuf:  times SAVELEN db 0
buf:      times 80 db 0
tmpslot:  times A_MAP db 0
          dw identity,2000
          times ASIZE-A_MAP-4 db 0
slots:    times NS*ASIZE db 0
var_end:
G1_FINISH
