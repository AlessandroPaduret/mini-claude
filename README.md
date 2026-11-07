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
- **Clic destro**: gli scrivi un messaggio e ti risponde davvero. Usa il comando `claude` (Claude Code) già installato e loggato, con il modello Haiku, senza strumenti; ci mette circa 5–7 secondi, nel frattempo pensa con i puntini.
- **Occhi**: quando il cursore passa sul desktop scoperto ti segue con gli occhi. Se è vicino si ferma, si gira e ti guarda (finché muovi il cursore); se ci passi sopra arrossisce. Quando sta fermo respira.
- **Terminale**: con l'hook di fish (vedi Installazione) un comando fallito lo rattrista e lui lo commenta (127 = comando non trovato, 126 = permesso negato, tre/sei/dieci errori di fila); un comando di almeno 15 secondi finito bene lo fa festeggiare. Al massimo un commento ogni 15 secondi.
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
- Quando atterrano si schiacciano un attimo; quando saltano si allungano.
- Anche loro ti guardano: i più vicini al cursore (fino a 48) muovono gli occhi verso di lui.
- **Drag and drop**: tienilo premuto (o trascinalo subito) e spostalo dove vuoi. Quando lo prendi si schiaccia e si allunga, mentre è in mano scalcia e dondola come un pendolo (lo tieni per la testa) e sta davanti alle finestre. Al rilascio cade giù e atterra sulla finestra o sul fondo sotto di lui. Se lo rilasci mentre muovi il mouse di scatto, viene lanciato con quella velocità, e se il lancio è forte vola girando su se stesso.

### Le photocard
| Widget | Forma | Clic | Claude che esce |
|---|---|---|---|
| Keeho (`photos/keeho.png`) | quadrata, 230 px | spawna un Claude-Keeho | cappuccio a righe, frangia, occhi azzurri, collanina |
| 312 / 삼한이 (`photos/sam.png`) | tonda, 180 px | spawna un Claude-312 | verde, antenne, ciuffo di foglie, coniglietto, occhioni |

- Le foto si mettono in `photos/` (vedi `photos/README.md`); se una manca, quella photocard non compare.
- **Tenere premuto e trascinare** per spostarle (la posizione non viene salvata: al riavvio tornano in basso a sinistra).
- Cliccando un Claude travestito fa un saltino con i cuoricini (restano travestiti, non fanno le azioni del Claude principale).

## Come funziona

Tutto sta in `shell.qml`, un unico file QML eseguito da Quickshell.

- **Una finestra trasparente a tutto schermo.** È un `PanelWindow` del protocollo *layer-shell* di Wayland, cioè lo stesso tipo di superficie che usano barre e sfondi. Non ha bordi, non occupa spazio e non compare tra le finestre.
- **Click-through con la maschera.** Finché sta dietro alle finestre la superficie riceve il puntatore su tutto lo schermo: le finestre stanno sopra e prendono i loro clic come sempre, a noi arriva solo il desktop scoperto. Così si sa dov'è il cursore (un `HoverHandler`), che altrimenti su Wayland non si può sapere. Quando passa davanti a tutto, la maschera (`mask: Region { ... }`) si restringe al Claude principale, alle photocard e alla folla, e il resto passa alle finestre sotto. Durante inseguimento e battaglia è a tutto schermo.
- **Dietro o davanti alle finestre.** Normalmente la superficie sta sul livello `Bottom` (sopra lo sfondo, sotto le finestre). Quando il Claude fa un'azione passa a `Overlay`, davanti a tutto, e poi torna giù. La regola è la proprietà `onTop`.
- **Tastiera solo quando serve.** La tastiera viene presa (`WlrKeyboardFocus.Exclusive`) solo mentre ti chiede un numero.
- **Rendering sulla GPU.** Qt Quick disegna con OpenGL sulla scheda video (render loop in un thread separato). Il `Canvas` di QML invece rasterizza con la CPU, quindi non viene più usato:
  - **`GCanvas.qml`** sostituisce il `Canvas` con la stessa API 2D (`fillRect`, `arc`, `fill`, `stroke`, trasformazioni, `fillText`, gradienti), ma trasforma ogni disegno in oggetti del scene graph: `Rectangle`, `Shape` con `CurveRenderer` (antialiasing calcolato nello shader) e `Text`. I disegni statici (photocard, cursori, ball, corna) hanno `cached: true`: la GPU li renderizza una volta in una texture e poi li disegna come un solo quadrato.
  - **Shader** (`shaders/*.frag`, compilati in `.qsb` con `qsb`): il portale della kamehameha e lo "static" del jumpscare sono calcolati pixel per pixel dalla GPU.
  - **Particelle** (coriandoli, fumo, cuoricini): un pool di `Rectangle` riusati, con un tetto di 1500 particelle.
  - **Pioggia Matrix**: glifi `Text` riusati, la scia sfuma con `OpacityAnimator` nel thread di rendering.
- **La folla regge migliaia di Claude.**
  - All'avvio ogni look (colore + travestimento) viene renderizzato dalla GPU una volta sola in una texture 3×3 con tutte le pose (`ClaudeLook.qml` + `grabToImage`, salvata in `$XDG_RUNTIME_DIR`). Ogni Claude è poi una sola `Image`: posa, battito di ciglia e gambe si scelgono cambiando l'allineamento, quindi la texture non viene mai ricaricata e i Claude con lo stesso look finiscono nella stessa draw call.
  - Chi cammina non viene mosso da JavaScript: riceve un segmento "da qui a lì in N ms" e lo anima un `XAnimator` nel thread di rendering. JavaScript interviene solo agli eventi (bordo, pausa, giravolta, salto, ciglia, atterraggio, clic); solo chi cade o è in mano fa fisica a ogni frame.
  - Le zone cliccabili non sono una per Claude, perché con migliaia di `Region` Quickshell ricalcola di continuo la maschera. Sono una griglia di celle da 16 px unita in poche decine di rettangoli, che coprono anche il tragitto dei prossimi 250 ms. Quale Claude hai cliccato lo calcola `crowdAt()` con le posizioni esatte; un solo `MouseArea` gestisce clic e drag di tutta la folla.
  - La texture ha 9 pose: camminata (2), occhi chiusi (2), in mano (2), caduta, schiacciato (atterraggio) e allungato (salita).
  - Gli occhi che seguono il cursore sono un pool di piccoli `Item` riusati: si appoggiano solo sui Claude più vicini al cursore, diventando figli del loro `Item`.
  - Uno spawn crea solo il nuovo Claude (`ListModel.append`), senza ricreare la folla.
  - Misure su questa macchina (Radeon 840M), CPU del processo: a riposo 4%, 100 Claude 9%, 300 Claude 12%, 1000 Claude 21%, 3000 Claude 58%.
  - Provati e scartati perché più lenti: `AnimatedSprite` e uno `ShaderEffect` per ogni Claude (la GPU non li raggruppa, il rendering andava al 99–130%), e `OpacityAnimator` per le gambe (73%).
- **Camminare sulle finestre.** Ogni secondo (solo se c'è almeno un Claude spawnato) legge `niri msg -j windows` e `niri msg -j workspaces`. niri non dà la posizione a schermo delle finestre affiancate, quindi la ricostruisce dal layout: larghezze delle colonne, gap di 16 px, scorrimento minimo come fa niri con `center-focused-column "never"`, e la cima di ogni colonna calcolata dal fondo dello schermo (così la barra in alto non sfasa nulla). Il risultato è una lista di "piattaforme" su cui la folla cammina, con gravità e salti.
- **Suoni.** L'urlo del jumpscare è `scream.wav`. La voce kawaii è `espeak-ng` in coreano con voce femminile, alzata di tono e con vibrato tramite `ffmpeg`, riprodotta con `pw-play`.
- **Comandi dall'esterno.** Un `IpcHandler` espone delle funzioni chiamabili da terminale:

  ```sh
  qs ipc --pid $(pgrep -f '^qs -p .*mini-claude/shell.qml') call miniclaude <funzione>
  ```

  Funzioni: `chat <messaggio>`, `term <codice> <ms> <comando>` (quello che chiama l'hook di fish), `spawn`, `spawnMany <n>` (stress test), `bench` (tempi delle funzioni della folla), `clear`, `keeho`, `sam`, `number <n>`, `demo` (mostra tutti i numeri uno dopo l'altro), `stop`, `kame`, `idol`, `idolVoce`, `poke`, `pokeBall`, `plats` (stampa le piattaforme calcolate e quanti Claude ci sono).

  `bin/mini-claude-call <funzione>` fa la stessa cosa, ma se il mini Claude non gira o ha perso la sua superficie lo riavvia prima.

## File

| File | Cosa è |
|---|---|
| `shell.qml` | tutto il programma |
| `GCanvas.qml` | sostituto del `Canvas` che disegna con la GPU |
| `ClaudeLook.qml` | aspetto dei Claude della folla (stampo per le texture delle pose) |
| `shaders/*.frag`, `*.qsb` | shader del portale e dello static (sorgente e compilato) |
| `photos/` | le foto delle photocard: non sono nel repo, le metti tu (vedi `photos/README.md`) |
| `scream.wav` | suono del jumpscare (sintetizzato) |
| `bin/mini-claude` | accende/spegne (copia di `~/.local/bin/mini-claude`) |
| `bin/mini-claude-call` | chiama una funzione IPC, riavviando se serve (copia di `~/.local/bin/mini-claude-call`) |
| `extras/niri-keybinds.kdl` | le due scorciatoie da aggiungere a niri |
| `extras/mini-claude.fish` | hook di fish per le reazioni al terminale |

## Installazione su un'altra macchina

1. Serve un compositor Wayland con layer-shell e una GPU con OpenGL (niri per far camminare i Claude sulle finestre), Quickshell (`qs`), e per i suoni `espeak-ng`, `ffmpeg`, `pipewire` (`pw-play`).
2. Copia questa cartella in `~/.config/mini-claude/`.
3. Copia `bin/*` in `~/.local/bin/` e rendili eseguibili.
4. Aggiungi le righe di `extras/niri-keybinds.kdl` ai `binds` di niri, sostituendo `YOU` con il tuo utente.
5. Facoltativo: copia `extras/mini-claude.fish` in `~/.config/fish/conf.d/` per le reazioni al terminale (vale per le nuove shell; per toglierlo basta cancellarlo). Per la chat serve `claude` (Claude Code) nel `PATH`, già loggato.

## Limiti noti

- Non funziona su Windows, macOS, X11 né sul telefono: dipende da Quickshell e layer-shell. Il calcolo delle piattaforme dipende da niri.
- Il layout ricostruito presume gap 16 px e `center-focused-column "never"`; con altre impostazioni le piattaforme possono essere sfasate.
- Le finestre in modalità a schede o a schermo intero non sono gestite in modo speciale.
- Oltre qualche migliaio di Claude il processo supera un core. `spawnMany` con numeri enormi blocca per qualche secondo mentre li crea.
- Gli shader vanno ricompilati dopo una modifica: `/usr/lib/qt6/bin/qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o x.frag.qsb x.frag`.
- La posizione delle photocard non viene salvata.
- Gli occhi seguono il cursore solo quando passa sul desktop scoperto, sul Claude o sulle photocard: sopra le finestre degli altri Wayland non lo dice.
- I clic sul desktop scoperto (lo sfondo) arrivano al mini Claude e non allo sfondo.
- Ogni messaggio in chat è una richiesta a Claude: usa il tuo account.
- `noctalia-qs` è compilato per Qt 6.11 mentre il sistema ha Qt 6.12: Quickshell avvisa che potrebbe crashare.
- Le foto delle photocard non sono incluse: senza file in `photos/` le photocard non compaiono.
