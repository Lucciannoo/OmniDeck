# OmniDeck pentru Windows, Linux și macOS

OmniDeck reunește 103 instrumente într-un panou pe care îl poți deschide din zona de notificări. Proiectul pornește de la [QUANT 1.26.0](https://github.com/noqter/QUANT/tree/v1.26.0), publicat de noqter și colaboratorii săi sub [licența MIT](../LICENSE).

## Prima pornire pe Windows

Pe Windows 10 sau 11 x64, poți porni aplicația din folderul de lucru prin **OmniDeck.exe**. Dacă folosești varianta portabilă, extrage mai întâi tot ZIP-ul. Folderul `tools` și fișierele DLL trebuie să rămână lângă executabil. Pentru instalarea în contul tău Windows, folosește un singur instalator, **OmniDeck-Setup.exe** sau **OmniDeck-Setup.msi**.

Interfața pornește în engleză. Poți alege și ceha în **Settings → General → Language**. Setările sunt în `%APPDATA%\OmniDeck`, iar fișierele rezultate ajung implicit în `Downloads\OmniDeck`. Pentru actualizări, **View releases** deschide pagina proiectului în browser.

> **Captura în fundal este activată implicit.** Oprește captura curentă din **Tools → Clipping** și dezactivează **Settings → General → Auto-start clips** dacă vrei să rămână oprită la următoarea pornire. Închiderea ferestrei poate lăsa aplicația activă în zona de notificări. O poți închide complet cu **Quit**.

## Linux

Pentru Ubuntu sau Debian pe 64 de biți (amd64), folosește installerul `.deb`. Dacă îl descarci din [GitHub Actions](https://github.com/Lucciannoo/OmniDeck/actions/workflows/linux.yml), alege **OmniDeck-linux-deb-amd64** dintr-o rulare reușită și extrage arhiva ZIP. Deschide un terminal în folderul cu cele două fișiere. Verifică mai întâi suma de control și continuă doar dacă rezultatul este `OK`.

```sh
sha256sum -c omnideck_1.26.0-1_amd64.deb.sha256
sudo apt install ./omnideck_1.26.0-1_amd64.deb
```

Deschide **OmniDeck** din meniul de aplicații sau rulează `omnideck-linux`. APT instalează bibliotecile necesare. Pentru OCR, importul documentelor și alte funcții există [componente opționale](linux.md#runtime-tools). Varianta portabilă este fișierul `.AppImage`.

Pentru dezinstalare, închide aplicația și rulează `sudo apt remove omnideck`. Setările personale și fișierele exportate rămân pe disc.

## macOS

Versiunea pentru Mac este în stadiul **alpha** și necesită macOS 15 sau mai nou. Interfața este disponibilă în engleză și germană. În meniul Apple, deschide **Despre acest Mac**. Dacă vezi un cip Apple din seria M, alege `arm64`. Pentru un procesor Intel, alege `x86_64`.

[Fluxul Native macOS](https://github.com/Lucciannoo/OmniDeck/actions/workflows/macos.yml) pornește numai la comanda **Run workflow**. O rulare poate consuma minute facturabile din contul GitHub. Alege ramura `main` și una dintre variantele de mai jos.

| Opțiune | Ce se compilează |
| --- | --- |
| `arm64` | Varianta de bază pentru Apple Silicon |
| `x86_64` | Varianta de bază pentru Intel, încă experimentală |
| `both` | Ambele variante de bază, în două rulări separate |
| `arm64-expanded` | Varianta pentru Apple Silicon cu Node.js, yt-dlp, FFmpeg, ffprobe, ONNX Runtime și modelele Spleeter. Este destinată [uzului privat](../THIRD_PARTY.md#native-macos-build). |

După ce trec testele, pachetele apar în **Artifacts** pe pagina rulării. Fluxul le păstrează până la 7 zile și nu le publică în **Releases**. Descarcă arhiva corespunzătoare procesorului și extrage-o. În Terminal, din folderul extras, rulează `shasum -a 256 -c *-SHA256SUMS.txt`. Verifică dacă ambele fișiere au rezultatul `OK`.

- **Instalare prin DMG** — deschide imaginea și trage **OmniDeck.app** în **Applications**.
- **Varianta portabilă** — extrage ZIP-ul din interior și deschide **OmniDeck.app**. Aplicația păstrează preferințele și exporturile separat de pachet.

Aplicația are semnătură ad hoc și nu este notarizată de Apple. [Gatekeeper](https://support.apple.com/ro-ro/102445) poate bloca deschiderea fișierelor descărcate. [Ghidul pentru Mac](macos.md#build) include pașii pentru compilarea locală.

În varianta de bază, verifică în **Settings → Local tools** ce componente sunt instalate. Conversia video folosește FFmpeg și ffprobe, conectarea telefonului folosește Node.js, iar unele descărcări necesită yt-dlp. Din **Settings → Permissions** poți acorda acces la ecran, microfon sau rețea când ai nevoie de aceste funcții.

## Ce arată videoclipul pe Windows

În [prezentarea lui Noqter](https://www.youtube.com/watch?v=Jv6gL_dWMUo), prima problemă este trimiterea unui clip prea mare pe Discord. Autorul extinde apoi ideea la alte operații scurte pe care le folosește ocazional. Panoul compact, căutarea și favoritele îi permit să ajungă rapid la o unealtă, iar panoul extins oferă descrieri când explorează catalogul. În clip sunt menționate peste 80 de unelte. Versiunea 1.26.0 folosită aici are 103 active pe Windows.

| Moment | Demonstrație | Cum o reproduci în OmniDeck |
|---|---|---|
| [0:23–0:47](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=23s) | Un clip depășește limita de încărcare. | Apasă **Ctrl + K**, caută **Fit** și trage clipul în fereastră. Alege limita în MB și apasă **Fit to size**. Fișierul original rămâne intact. |
| [0:50–1:10](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=50s) | Fereastra mică din zona de notificări se poate extinde. | Apasă **Ctrl + M** sau trage de colțul ferestrei. Selectează steluța unui instrument ca să îl regăsești în **Favorites**. |
| [1:12–1:41](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=72s) | Autorul descrie consumul de GPU al prototipului și salvarea ultimelor 30 de secunde. | Cu **Clipping** activ, apasă **Ctrl + Alt + F10** pentru a păstra ultimele secunde. Pentru o înregistrare obișnuită, folosește **Ctrl + Alt + F9**. Calitatea și consumul depind de placa video și de setări. |
| [2:01–2:13](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=121s) | Transfer între iPhone și Windows printr-un cod QR. | Conectează dispozitivele la aceeași rețea de încredere, deschide **Phone transfer**, adaugă fișiere și apasă **Start sharing**. Scanează codul cu telefonul și încheie sesiunea cu **Stop sharing**. |

Pentru un clip de joc, ordinea practică este **Clipping → Library → Fit**. Aplică limita serviciului pe care îl folosești și verifică rezultatul înainte să îl trimiți. **Phone transfer** folosește o legătură locală necriptată. Oricine are linkul și acces la acea rețea poate vedea fișierele partajate. Evită documentele sensibile.

## Dezvoltare pe Windows

Codul sursă, istoricul și licențele sunt în repozitoriu. Dependențele binare mari se restaurează separat din versiunea originală cu `restore-tools.ps1 -Download`. Scriptul verifică arhiva și fiecare fișier înainte de copiere. [Ghidul de compilare](build.md) explică pașii pentru Rust, C++ și Windows SDK.
