# OmniDeck pentru Windows

OmniDeck reunește 103 instrumente într-un panou pe care îl poți deschide din zona de notificări. Proiectul pornește de la [QUANT 1.26.0](https://github.com/noqter/QUANT/tree/v1.26.0), publicat de noqter și colaboratorii săi sub [licența MIT](../LICENSE).

## Prima pornire

Pe Windows 10 sau 11 x64, poți porni aplicația din folderul de lucru prin **OmniDeck.exe**. Dacă folosești varianta portabilă, extrage mai întâi tot ZIP-ul. Folderul `tools` și fișierele DLL trebuie să rămână lângă executabil. Pentru instalarea în contul tău Windows, folosește un singur instalator, **OmniDeck-Setup.exe** sau **OmniDeck-Setup.msi**.

Interfața pornește în engleză. Poți alege și ceha în **Settings → General → Language**. Setările sunt în `%APPDATA%\OmniDeck`, iar fișierele rezultate ajung implicit în `Downloads\OmniDeck`. Pentru actualizări, **View releases** deschide pagina proiectului în browser.

> **Captura în fundal este activată implicit.** Oprește captura curentă din **Tools → Clipping** și dezactivează **Settings → General → Auto-start clips** dacă vrei să rămână oprită la următoarea pornire. Închiderea ferestrei poate lăsa aplicația activă în zona de notificări. O poți închide complet cu **Quit**.

## Ce arată videoclipul

În [prezentarea lui Noqter](https://www.youtube.com/watch?v=Jv6gL_dWMUo), prima problemă este trimiterea unui clip prea mare pe Discord. Autorul extinde apoi ideea la alte operații scurte pe care le folosește ocazional. Panoul compact, căutarea și favoritele îi permit să ajungă rapid la o unealtă, iar panoul extins oferă descrieri când explorează catalogul. În clip sunt menționate peste 80 de unelte. Versiunea 1.26.0 folosită aici are 103 active pe Windows.

| Moment | Demonstrație | Cum o reproduci în OmniDeck |
|---|---|---|
| [0:23–0:47](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=23s) | Un clip depășește limita de încărcare. | Apasă **Ctrl + K**, caută **Fit** și trage clipul în fereastră. Alege limita în MB și apasă **Fit to size**. Fișierul original rămâne intact. |
| [0:50–1:10](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=50s) | Fereastra mică din zona de notificări se poate extinde. | Apasă **Ctrl + M** sau trage de colțul ferestrei. Selectează steluța unui instrument ca să îl regăsești în **Favorites**. |
| [1:12–1:41](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=72s) | Autorul descrie consumul de GPU al prototipului și salvarea ultimelor 30 de secunde. | Cu **Clipping** activ, apasă **Ctrl + Alt + F10** pentru a păstra ultimele secunde. Pentru o înregistrare obișnuită, folosește **Ctrl + Alt + F9**. Calitatea și consumul depind de placa video și de setări. |
| [2:01–2:13](https://www.youtube.com/watch?v=Jv6gL_dWMUo&t=121s) | Transfer între iPhone și Windows printr-un cod QR. | Conectează dispozitivele la aceeași rețea de încredere, deschide **Phone transfer**, adaugă fișiere și apasă **Start sharing**. Scanează codul cu telefonul și încheie sesiunea cu **Stop sharing**. |

Pentru un clip de joc, ordinea practică este **Clipping → Library → Fit**. Aplică limita serviciului pe care îl folosești și verifică rezultatul înainte să îl trimiți. **Phone transfer** folosește o legătură locală necriptată. Oricine are linkul și acces la acea rețea poate vedea fișierele partajate. Evită documentele sensibile.

## Pentru dezvoltare

Codul sursă, istoricul și licențele sunt în repozitoriu. Dependențele binare mari se restaurează separat din versiunea originală cu `restore-tools.ps1 -Download`. Scriptul verifică arhiva și fiecare fișier înainte de copiere. [Ghidul de compilare](build.md) explică pașii pentru Rust, C++ și Windows SDK.
