# Mini Claude

Un piccolo Claude in pixel art che vive sul desktop: cammina sul fondo dello schermo, reagisce ai clic, fa meme, si arrabbia, spara kamehameha e si può moltiplicare a volontà. In alto a sinistra c'è un dock a cartella da cui escono dei Claude "travestiti".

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
- Cadono dall'alto, camminano sul fondo dello schermo e **sopra le finestre**, saltano da una finestra all'altra e camminano anche sopra il dock e sopra le foto del desktop di `~/.config/photo-widget` (quando sono accese: le loro posizioni sono in `/run/user/1000/photo-widgets.json`).
- Non c'è un limite al numero.
- Se ne clicchi uno, si scambia di posto con il Claude principale (sono identici), che fa l'azione proprio lì.
- Quando atterrano si schiacciano un attimo; quando saltano si allungano.
- Anche loro ti guardano: i più vicini al cursore (fino a 48) muovono gli occhi verso di lui.
- **Drag and drop**: tienilo premuto (o trascinalo subito) e spostalo dove vuoi. Quando lo prendi si schiaccia e si allunga, mentre è in mano scalcia e dondola come un pendolo (lo tieni per la testa) e sta davanti alle finestre. Al rilascio cade giù e atterra sulla finestra o sul fondo sotto di lui. Se lo rilasci mentre muovi il mouse di scatto, viene lanciato con quella velocità, e se il lancio è forte vola girando su se stesso.

### Il dock a cartella
In alto a sinistra c'è una cartella, come quelle delle app: aperta è un dock verticale con uno slot per ogni tipo di Claude.

- **Clic su uno slot**: spawna quel tipo di Claude, che salta fuori verso destra.
- Tipi: Claude classico, Keeho e il gruppo **BBNEXDO**: una sottoicona con tutti e sei in posa (come nella foto del gruppo) che al clic si apre e mostra i suoi membri sotto, e al secondo clic si richiude. Dentro, in ordine, ci sono le skin in pixel art MYNGMYNG (lupacchiotto grigio col muso bianco e il nasone nero), CATBBI (gattina crema a macchie arancioni), DALRING (lontra assonnata), HAN TATPUNG (gatto grigio imbronciato con gli occhialini da nuoto), 312 e WOONBABY (omino bianco tutto faccia, con i guantoni rossi).
- **Clic sulla linguetta arancione**: chiude la cartella (diventa un'icona con le anteprime 2×2) o la riapre.
- Ogni slot mostra la foto `photos/dock/<id>.png`; finché manca c'è il Claude stesso come segnaposto, che cammina quando ci passi sopra.
- Per aggiungere un tipo: il disegno va in `skinPixels` (e gli occhi in `skinEyes`) in `ClaudeLook.qml`, come lista di rettangoli `[x, y, w, h, colore, raggio, bordo]`; poi una riga in `dockTypes` in `shell.qml` (con `group: "<id>"` finisce dentro un gruppo di `dockGroups`), e se vuoi che gli occhi seguano il cursore anche una in `crowdSkinEyes`.

## Come funziona

Tutto sta in `shell.qml`, un unico file QML eseguito da Quickshell.

- **Una finestra trasparente a tutto schermo.** È un `PanelWindow` del protocollo *layer-shell* di Wayland, cioè lo stesso tipo di superficie che usano barre e sfondi. Non ha bordi, non occupa spazio e non compare tra le finestre.
- **Click-through con la maschera.** Finché sta dietro alle finestre la superficie riceve il puntatore su tutto lo schermo: le finestre stanno sopra e prendono i loro clic come sempre, a noi arriva solo il desktop scoperto. Così si sa dov'è il cursore (un `HoverHandler`), che altrimenti su Wayland non si può sapere. Quando passa davanti a tutto, la maschera (`mask: Region { ... }`) si restringe al Claude principale, al dock e alla folla, e il resto passa alle finestre sotto. Durante inseguimento e battaglia è a tutto schermo.
- **Dietro o davanti alle finestre.** Normalmente la superficie sta sul livello `Bottom` (sopra lo sfondo, sotto le finestre). Quando il Claude fa un'azione passa a `Overlay`, davanti a tutto, e poi torna giù. La regola è la proprietà `onTop`.
- **Tastiera solo quando serve.** La tastiera viene presa (`WlrKeyboardFocus.Exclusive`) solo mentre ti chiede un numero.
- **Rendering sulla GPU.** Qt Quick disegna con OpenGL sulla scheda video (render loop in un thread separato). Il `Canvas` di QML invece rasterizza con la CPU, quindi non viene più usato:
  - **`GCanvas.qml`** sostituisce il `Canvas` con la stessa API 2D (`fillRect`, `arc`, `fill`, `stroke`, trasformazioni, `fillText`, gradienti), ma trasforma ogni disegno in oggetti del scene graph: `Rectangle`, `Shape` con `CurveRenderer` (antialiasing calcolato nello shader) e `Text`. I disegni statici (cursori, ball, corna) hanno `cached: true`: la GPU li renderizza una volta in una texture e poi li disegna come un solo quadrato.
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

  Funzioni: `chat <messaggio>`, `term <codice> <ms> <comando>` (quello che chiama l'hook di fish), `spawn`, `spawnMany <n>` (stress test), `bench` (tempi delle funzioni della folla), `clear`, `keeho`, `sam` (come cliccare gli slot del dock), `spawnType <id>` (uno dei tipi del dock), `folder` (apre/chiude il dock), `group bbnexdo` (apre/chiude il gruppo), `number <n>`, `demo` (mostra tutti i numeri uno dopo l'altro), `stop`, `kame`, `idol`, `idolVoce`, `poke`, `pokeBall`, `plats` (stampa le piattaforme calcolate e quanti Claude ci sono).

  `bin/mini-claude-call <funzione>` fa la stessa cosa, ma se il mini Claude non gira o ha perso la sua superficie lo riavvia prima.

## File

| File | Cosa è |
|---|---|
| `shell.qml` | tutto il programma |
| `GCanvas.qml` | sostituto del `Canvas` che disegna con la GPU |
| `ClaudeLook.qml` | aspetto dei Claude della folla (stampo per le texture delle pose) |
| `shaders/*.frag`, `*.qsb` | shader del portale e dello static (sorgente e compilato) |
| `photos/` | le foto delle icone del dock: non sono nel repo, le metti tu (vedi `photos/README.md`) |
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
- Il dock non si sposta e non ricorda se era chiuso.
- Gli occhi seguono il cursore solo quando passa sul desktop scoperto, sul Claude o sul dock: sopra le finestre degli altri Wayland non lo dice.
- I clic sul desktop scoperto (lo sfondo) arrivano al mini Claude e non allo sfondo.
- Ogni messaggio in chat è una richiesta a Claude: usa il tuo account.
- `noctalia-qs` è compilato per Qt 6.11 mentre il sistema ha Qt 6.12: Quickshell avvisa che potrebbe crashare.
- Le foto del dock non sono incluse: senza file in `photos/dock/` gli slot mostrano il Claude come segnaposto.
