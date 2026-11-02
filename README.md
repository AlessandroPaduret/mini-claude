# Mini Claude

Un piccolo Claude in pixel art che vive sul desktop: cammina sul fondo dello schermo, reagisce ai clic, fa meme, si arrabbia, spara kamehameha e si può moltiplicare a volontà. In più ci sono due photocard decorate da cui escono dei Claude "travestiti".

Funziona **solo su Linux con Wayland**, ed è pensato per **niri** con **Quickshell** (qui `noctalia-qs`).

## Avvio

```sh
mini-claude          # lo accende; rilanciato, lo spegne
```

Oppure a mano: `qs -p ~/.config/mini-claude/shell.qml`.

| Tasto | Cosa fa |
|---|---|
| `Mod+Shift+C` | spawna un Claude (se il mini Claude non gira, prima lo avvia) |
| `Mod+Shift+X` | fa sparire tutti i Claude spawnati |

## Cosa si può fare

### Il Claude principale
- **Clic**: un'azione a caso tra fun fact, esplosione (prima ti guarda e dice qualcosa), rabbia, fiore che esplode in coriandoli, "SIX SEVENNN" al centro dello schermo, richiesta di un numero, idol coreano (a volte parla con una voce kawaii).
- **Clic mentre è arrabbiato**: diventa più grosso e cambia colore. Al 12° clic ti insegue, ti ruba il cursore e se lo porta fuori schermo.
- **Tenere premuto**: carica una kamehameha. Al rilascio c'è vento, lui vola via urlando stile Team Rocket, poi un altro Claude esce da un portale e con uno schiocco di dita lo fa ricomparire.

### La richiesta del numero
| Numero | Cosa succede |
|---|---|
| `67` | jumpscare stile FNAF, con Claude al posto di Foxy |
| `69` | occhiali da sole, "nice." |
| `420` | si fa un viaggio filosofico sui cursori |
| `42` | la risposta alla domanda fondamentale |
| `404` | sparisce dietro a un finto errore |
| `1337` | modalità h4ck3r con effetto Matrix |
| `9000` | IT'S OVER 9000!!! |
| `666` | si fa demoniaco |
| `777` | slot machine e jackpot |
| `21` | quanto fa 9 + 10? |
| `3` | ti mostra i bicipiti e prende in giro i tuoi |
| `poke` | battaglia Pokémon: puoi solo lanciare la ball, il cursore diventa un omino che balla |
| altri numeri | una battuta sul numero |
| non-numeri | "Bocciato" |

### I Claude spawnati
- Cadono dall'alto, camminano sul fondo dello schermo e **sopra le finestre**, saltano da una finestra all'altra e camminano anche sopra le photocard.
- Non c'è un limite al numero.
- Se ne clicchi uno, si scambia di posto con il Claude principale (sono identici), che fa l'azione proprio lì.
- **Drag and drop**: tienilo premuto (o trascinalo subito) e spostalo dove vuoi; mentre è in mano scalcia. Al rilascio cade giù e atterra sulla finestra o sul fondo sotto di lui. Se lo rilasci mentre muovi il mouse di scatto, viene lanciato con quella velocità.

### Le photocard
| Widget | Forma | Clic | Claude che esce |
|---|---|---|---|
| Keeho (`keeho.png`) | quadrata, 230 px | spawna un Claude-Keeho | cappuccio a righe, frangia, occhi azzurri, collanina |
| 312 / 삼한이 (`sam.png`) | tonda, 180 px | spawna un Claude-312 | verde, antenne, ciuffo di foglie, coniglietto, occhioni |

- **Tenere premuto e trascinare** per spostarle (la posizione non viene salvata: al riavvio tornano in basso a sinistra).
- Cliccando un Claude travestito fa un saltino con i cuoricini (restano travestiti, non fanno le azioni del Claude principale).

## Come funziona

Tutto sta in `shell.qml`, un unico file QML eseguito da Quickshell.

- **Una finestra trasparente a tutto schermo.** È un `PanelWindow` del protocollo *layer-shell* di Wayland, cioè lo stesso tipo di superficie che usano barre e sfondi. Non ha bordi, non occupa spazio e non compare tra le finestre.
- **Click-through con la maschera.** La finestra copre tutto lo schermo, ma riceve i clic solo nelle zone elencate in `mask: Region { ... }`: il Claude principale, le due photocard e ogni Claude spawnato (ognuno ha la sua `Region`, aggiornata a ogni frame). Fuori da lì i clic passano alle finestre sotto. Durante inseguimento e battaglia la maschera diventa a tutto schermo.
- **Dietro o davanti alle finestre.** Normalmente la superficie sta sul livello `Bottom` (sopra lo sfondo, sotto le finestre). Quando il Claude fa un'azione passa a `Overlay`, davanti a tutto, e poi torna giù. La regola è la proprietà `onTop`.
- **Tastiera solo quando serve.** La tastiera viene presa (`WlrKeyboardFocus.Exclusive`) solo mentre ti chiede un numero.
- **Animazioni.** Un timer a 16 ms muove Claude, particelle e folla. Il rendering è accelerato in hardware: Qt Quick usa la GPU via OpenGL (RHI, render loop a thread separato). Per questo le cose che si muovono a ogni frame sono fatte di semplici `Rectangle` del scene graph, che la GPU disegna in blocco: i Claude spawnati e le particelle (coriandoli, fumo, cuoricini, presi da un pool di oggetti riusati). Il `Canvas` di QML invece viene rasterizzato dalla CPU, quindi è usato solo per disegni piccoli o che cambiano di rado (lo sprite del Claude principale, le photocard, gli effetti dei meme). I meme sono sequenze temporizzate (`run([[ms, fn], ...])`) chiuse da `finishMeme()`.
- **Camminare sulle finestre.** Ogni secondo (solo se c'è almeno un Claude spawnato) legge `niri msg -j windows` e `niri msg -j workspaces`. niri non dà la posizione a schermo delle finestre affiancate, quindi la ricostruisce dal layout: larghezze delle colonne, gap di 16 px, scorrimento minimo come fa niri con `center-focused-column "never"`, e la cima di ogni colonna calcolata dal fondo dello schermo (così la barra in alto non sfasa nulla). Il risultato è una lista di "piattaforme" su cui la folla cammina, con gravità e salti.
- **Suoni.** L'urlo del jumpscare è `scream.wav`. La voce kawaii è `espeak-ng` in coreano con voce femminile, alzata di tono e con vibrato tramite `ffmpeg`, riprodotta con `pw-play`.
- **Comandi dall'esterno.** Un `IpcHandler` espone delle funzioni chiamabili da terminale:

  ```sh
  qs ipc --pid $(pgrep -f '^qs -p .*mini-claude/shell.qml') call miniclaude <funzione>
  ```

  Funzioni: `spawn`, `clear`, `keeho`, `sam`, `number <n>`, `demo` (mostra tutti i numeri uno dopo l'altro), `stop`, `kame`, `idol`, `idolVoce`, `poke`, `pokeBall`, `plats` (stampa le piattaforme calcolate e quanti Claude ci sono).

  `bin/mini-claude-call <funzione>` fa la stessa cosa, ma se il mini Claude non gira o ha perso la sua superficie lo riavvia prima.

## File

| File | Cosa è |
|---|---|
| `shell.qml` | tutto il programma |
| `keeho.png`, `sam.png` | immagini delle photocard (ritagliate da `~/Scaricati/keeho.webp` e `~/Scaricati/312.jpg`) |
| `scream.wav` | suono del jumpscare (sintetizzato) |
| `bin/mini-claude` | accende/spegne (copia di `~/.local/bin/mini-claude`) |
| `bin/mini-claude-call` | chiama una funzione IPC, riavviando se serve (copia di `~/.local/bin/mini-claude-call`) |
| `extras/niri-keybinds.kdl` | le due scorciatoie da aggiungere a niri |

## Installazione su un'altra macchina

1. Serve un compositor Wayland con layer-shell (niri per far camminare i Claude sulle finestre), Quickshell (`qs`), e per i suoni `espeak-ng`, `ffmpeg`, `pipewire` (`pw-play`).
2. Copia questa cartella in `~/.config/mini-claude/`.
3. Copia `bin/*` in `~/.local/bin/` e rendili eseguibili.
4. Aggiungi le righe di `extras/niri-keybinds.kdl` ai `binds` di niri, sostituendo `YOU` con il tuo utente.

## Limiti noti

- Non funziona su Windows, macOS, X11 né sul telefono: dipende da Quickshell e layer-shell. Il calcolo delle piattaforme dipende da niri.
- Il layout ricostruito presume gap 16 px e `center-focused-column "never"`; con altre impostazioni le piattaforme possono essere sfasate.
- Le finestre in modalità a schede o a schermo intero non sono gestite in modo speciale.
- Ogni nuovo spawn ricrea tutti i Claude della folla, quindi con molte centinaia rallenta.
- La posizione delle photocard non viene salvata.
- `noctalia-qs` è compilato per Qt 6.11 mentre il sistema ha Qt 6.12: Quickshell avvisa che potrebbe crashare.
- `keeho.png` è una foto di una persona reale: va bene per uso personale, non pubblicarla.
