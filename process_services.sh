#!/bin/bash

DEFAULT_SERVER="default_server"
FILE_URL="https://raw.githubusercontent.com/GreatMedivack/files/master/list.out"
DOWNLOADED_FILE="list.out"
ARCHIVE_DIR="archives"

echo "--- Запуск скрипта ---"

SERVER="${1:-$DEFAULT_SERVER}"
DATE=$(date +%d_%m_%Y)
FAILED_FILE="${SERVER}_${DATE}_failed.out"
RUNNING_FILE="${SERVER}_${DATE}_running.out"
REPORT_FILE="${SERVER}_${DATE}_report.out"
ARCHIVE_NAME="${SERVER}_${DATE}.tar.gz"

echo "Имя сервера: $SERVER"
echo "Текущая дата: $DATE"

echo "Скачивание файла $FILE_URL в $DOWNLOADED_FILE..."
curl -s -o "$DOWNLOADED_FILE" "$FILE_URL"
if [ $? -ne 0 ]; then echo "Ошибка: Не удалось скачать файл $FILE_URL. Выход."; exit 1; fi
echo "Файл скачан успешно."

echo "Обработка сервисов из $DOWNLOADED_FILE..."
> "$FAILED_FILE"
> "$RUNNING_FILE"

awk 'NR > 1 {
    name = $1
    status = $3

    gsub(/\r/, "", status) 

    sub(/-\w{10}-\w{5}$/, "", name)
    
    if (status == "Error" || status == "CrashLoopBackOff") {
        print name >> "'"$FAILED_FILE"'"
    } else if (status == "Running") {
        print name >> "'"$RUNNING_FILE"'"
    }
}' "$DOWNLOADED_FILE"

if [ $? -ne 0 ]; then echo "Ошибка: Не удалось обработать файл $DOWNLOADED_FILE. Выход."; exit 1; fi
echo "Сервисы обработаны. Результаты в $FAILED_FILE и $RUNNING_FILE."

echo "Создание файла отчета: $REPORT_FILE..."
RUNNING_COUNT=$(wc -l < "$RUNNING_FILE")
FAILED_COUNT=$(wc -l < "$FAILED_FILE")
CURRENT_USER=$(whoami)
REPORT_DATE_FORMATTED=$(date +%d/%m/%y)

cat <<EOF > "$REPORT_FILE"
Количество работающих сервисов: $RUNNING_COUNT
Количество сервисов с ошибками: $FAILED_COUNT
Имя системного пользователя: $CURRENT_USER
Дата: $REPORT_DATE_FORMATTED
EOF
chmod a+r "$REPORT_FILE"
echo "Файл отчета создан и права установлены."

echo "Архивация файлов в $ARCHIVE_DIR/$ARCHIVE_NAME..."
mkdir -p "$ARCHIVE_DIR"

ARCHIVE_CREATED=false
if [ -f "$ARCHIVE_DIR/$ARCHIVE_NAME" ]; then
    echo "Предупреждение: Архив $ARCHIVE_NAME уже существует в $ARCHIVE_DIR. Архивация пропущена."
else
    tar -czf "$ARCHIVE_DIR/$ARCHIVE_NAME" "$FAILED_FILE" "$RUNNING_FILE" "$REPORT_FILE" &>/dev/null
    if [ $? -ne 0 ]; then echo "Ошибка: Не удалось создать архив $ARCHIVE_DIR/$ARCHIVE_NAME. Выход."; exit 1; fi
    echo "Файлы успешно заархивированы."
    ARCHIVE_CREATED=true
fi

echo "Удаление временных файлов..."
rm -f "$DOWNLOADED_FILE" "$FAILED_FILE" "$RUNNING_FILE" "$REPORT_FILE"
echo "Очистка завершена."

echo "Проверка целостности архива..."
if [ "$ARCHIVE_CREATED" = true ] && [ -f "$ARCHIVE_DIR/$ARCHIVE_NAME" ]; then
    tar -tzf "$ARCHIVE_DIR/$ARCHIVE_NAME" &>/dev/null
    if [ $? -eq 0 ]; then
        echo "Проверка архива успешно завершена: $ARCHIVE_NAME не поврежден."
        echo "--- Скрипт успешно завершил работу. ---"
    else
        echo "Ошибка: Проверка архива не удалась. $ARCHIVE_NAME возможно поврежден."
        echo "--- Скрипт завершил работу с ошибкой. ---"
        exit 1
    fi
elif [ -f "$ARCHIVE_DIR/$ARCHIVE_NAME" ]; then
    echo "Архив $ARCHIVE_NAME уже существовал и был пропущен. Проверка старого архива пропущена."
    echo "--- Скрипт завершил работу. ---"
else
    echo "Ошибка: Архив $ARCHIVE_NAME не был найден после попытки архивации."
    echo "--- Скрипт завершил работу с ошибкой. ---"
    exit 1
fi