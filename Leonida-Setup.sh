#!/bin/sh
""":"
command -v python3 >/dev/null || { echo "Python 3.11+ required" >&2; exit 1; }
exec python3 -IB "$0" "$@"
":"""
import hashlib, json, re, stat, subprocess, sys, tempfile, zipfile
from pathlib import Path
from urllib.request import urlopen, Request
from urllib.error import URLError

import os
import sys

ROWS = """en|Experimental|Stable|Discontinued|Select a port|Cancel|Windows x64 executable|Read only|Demo|Close the game and launcher|Mods folder|Install or update|Yes|No|Installed|Downloading|Setup stopped|List ports|No verified Linux package. Use the offline ZIP.
pt_BR|Experimental|Estável|Descontinuado|Escolha um port|Cancelar|Executável Windows x64|Só leitura|Demonstração|Feche o jogo e o launcher|Pasta de mods|Instalar ou atualizar|Sim|Não|Instalado|Baixando|Instalação interrompida|Listar ports|Sem pacote Linux verificado. Use o ZIP offline.
pt_PT|Experimental|Estável|Descontinuado|Escolha uma versão|Cancelar|Executável Windows x64|Só de leitura|Demonstração|Feche o jogo e o iniciador|Pasta de mods|Instalar ou atualizar|Sim|Não|Instalado|A transferir|Instalação interrompida|Listar versões|Sem pacote Linux verificado. Use o ZIP offline.
es_ES|Experimental|Estable|Descatalogado|Elige una versión|Cancelar|Ejecutable de Windows x64|Solo lectura|Demostración|Cierra el juego y el lanzador|Carpeta de mods|Instalar o actualizar|Sí|No|Instalado|Descargando|Instalación interrumpida|Listar versiones|No hay paquete Linux verificado. Usa el ZIP sin conexión.
es_MX|Experimental|Estable|Descontinuado|Selecciona una versión|Cancelar|Ejecutable de Windows x64|Solo lectura|Demostración|Cierra el juego y el iniciador|Carpeta de mods|Instalar o actualizar|Sí|No|Instalado|Descargando|Instalación detenida|Mostrar versiones|No hay paquete Linux verificado. Usa el ZIP sin conexión.
de|Experimentell|Stabil|Eingestellt|Port auswählen|Abbrechen|Windows-x64-Programm|Nur lesen|Demo|Spiel und Launcher schließen|Mods-Ordner|Installieren oder aktualisieren|Ja|Nein|Installiert|Download läuft|Installation gestoppt|Ports anzeigen|Kein geprüftes Linux-Paket. Offline-ZIP verwenden.
fr|Expérimental|Stable|Abandonné|Choisir un portage|Annuler|Exécutable Windows x64|Lecture seule|Démo|Fermez le jeu et le lanceur|Dossier des mods|Installer ou mettre à jour|Oui|Non|Installé|Téléchargement|Installation interrompue|Lister les portages|Aucun paquet Linux vérifié. Utilisez le ZIP hors ligne.
it|Sperimentale|Stabile|Dismesso|Seleziona una versione|Annulla|Eseguibile Windows x64|Sola lettura|Demo|Chiudi il gioco e il launcher|Cartella delle mod|Installa o aggiorna|Sì|No|Installato|Download|Installazione interrotta|Elenca versioni|Pacchetto Linux non verificato. Usa lo ZIP offline.
pl|Eksperymentalny|Stabilny|Wycofany|Wybierz port|Anuluj|Plik wykonywalny Windows x64|Tylko odczyt|Demo|Zamknij grę i program uruchamiający|Folder modów|Zainstalować lub zaktualizować|Tak|Nie|Zainstalowano|Pobieranie|Przerwano instalację|Lista portów|Brak zweryfikowanej paczki Linux. Użyj ZIP offline.
ru|Экспериментальная|Стабильная|Поддержка прекращена|Выберите порт|Отмена|Программа Windows x64|Только чтение|Демо|Закройте игру и лаунчер|Папка модов|Установить или обновить|Да|Нет|Установлено|Загрузка|Установка остановлена|Список портов|Нет проверенного пакета Linux. Используйте автономный ZIP.
ja|実験版|安定版|提供終了|移植版を選択|キャンセル|Windows x64 実行ファイル|読み取り専用|デモ|ゲームとランチャーを終了してください|MOD フォルダー|インストールまたは更新|はい|いいえ|インストール完了|ダウンロード中|インストール中断|移植版一覧|検証済みの Linux パッケージがありません。オフライン ZIP を使用してください。
ko|실험 버전|안정 버전|지원 종료|포트 선택|취소|Windows x64 실행 파일|읽기 전용|데모|게임과 런처를 종료하세요|모드 폴더|설치 또는 업데이트|예|아니요|설치 완료|다운로드 중|설치 중단|포트 목록|확인된 Linux 패키지가 없습니다. 오프라인 ZIP을 사용하세요.
zh_CN|实验版|稳定版|已停用|选择移植版|取消|Windows x64 可执行文件|只读|演示|请关闭游戏和启动器|模组文件夹|安装或更新|是|否|已安装|正在下载|安装已停止|列出移植版|没有已验证的 Linux 软件包。请使用离线 ZIP。
zh_TW|實驗版|穩定版|已停止支援|選擇移植版|取消|Windows x64 執行檔|唯讀|示範|請關閉遊戲和啟動器|模組資料夾|安裝或更新|是|否|已安裝|下載中|安裝已停止|列出移植版|沒有已驗證的 Linux 套件。請使用離線 ZIP。"""
KEYS = "code experimental stable discontinued select cancel wine read demo close mods install yes no done download stopped list missing".split()
TABLE = {r.split('|')[0]:dict(zip(KEYS,r.split('|'),strict=True)) for r in ROWS.splitlines()}

def language():
    raw = next((os.getenv(k) for k in ("LX_LANGUAGE","LC_ALL","LC_MESSAGES","LANG") if os.getenv(k)), "en")
    if "--language" in sys.argv:
        i = sys.argv.index("--language")
        if i+1<len(sys.argv):
            raw = sys.argv[i+1]
    raw = raw.split(".")[0].replace("-","_").lower()
    code = next((k for k in TABLE if k.lower()==raw),None)
    return TABLE[code or next((k for k in TABLE if k.split("_")[0]==raw.split("_")[0]),"en")]

ui = language()

REPO = "Geovannisz/leonida-exchange"
LIMIT = 128 * 1024**2

def fetch(url, limit):
    with urlopen(Request(url, headers={"User-Agent":"LeonidaExchange-Linux"}), timeout=45) as response:
        if not response.url.startswith("https://"):
            raise ValueError("Expected HTTPS")
        data = response.read(limit + 1)
        if len(data) > limit:
            raise ValueError("Download too large")
        return data

def latest():
    try:
        data = fetch(f"https://api.github.com/repos/{REPO}/releases/latest", 2**20)
    except URLError:
        data = fetch(f"https://raw.githubusercontent.com/{REPO}/main/stable.json", 2**20)
    release = json.loads(data)
    tag = release["tag_name"]
    if release.get("draft") or release.get("prerelease") or not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag):
        raise ValueError("Unexpected release")
    names = {a["name"] for a in release["assets"]}
    name = f"Leonida-Exchange-{tag[1:]}-linux.zip"
    if name not in names:
        name = name[:-4]+"-experimental.zip"
    hashes = [a.get("digest") for a in release["assets"] if a.get("name")==name]
    if len(hashes)!=1 or not re.fullmatch("sha256:[a-f0-9]{64}", hashes[0] or ""):
        raise ValueError(ui["missing"])
    return tag, name, hashes[0][7:]

def unpack(work, tag, name, digest):
    data = fetch(f"https://github.com/{REPO}/releases/download/{tag}/{name}", LIMIT)
    if hashlib.sha256(data).hexdigest()!=digest:
        raise ValueError("SHA-256 mismatch")
    archive = work / name
    archive.write_bytes(data)
    root = name[:-4]
    with zipfile.ZipFile(archive) as z:
        items = z.infolist()
        if len(items)>1500 or sum(i.file_size for i in items)>4*LIMIT:
            raise ValueError("Excessive archive size")
        seen = set()
        for i in items:
            parts = i.filename.split("/")
            if (parts[0]!=root or any(p in ("",".","..") for p in parts)
                or chr(92) in i.filename or ":" in i.filename or stat.S_ISLNK(i.external_attr>>16)
                or i.filename.casefold() in seen):
                raise ValueError("Invalid archive path")
            seen.add(i.filename.casefold())
        z.extractall(work)
    return work/root

def main():
    if sys.version_info < (3,11):
        raise ValueError("Python 3.11+ required")
    args = sys.argv[1:]
    if args in (["--help"], ["-h"]):
        print("sh Leonida-Setup.sh [--check | --list | --port ID [--target PATH]]")
        print("--list",ui["list"]," | --language"," ".join(TABLE))
        return 0
    tag,name,digest = latest()
    print("Leonida Exchange",tag,"| Linux",flush=True)
    if "--check" in args:
        return 0
    print(ui["download"],name,flush=True)
    with tempfile.TemporaryDirectory(prefix="leonida-") as tmp:
        root = unpack(Path(tmp),tag,name,digest)
        menu = root/"setup.py"
        if not menu.is_file():
            raise ValueError("Missing Linux setup.py")
        return subprocess.call([sys.executable,"-IB",str(menu),*args])

if __name__=="__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile, EOFError, KeyboardInterrupt) as err:
        print(ui["stopped"],err,file=sys.stderr)
        sys.exit(1)
