# Сохраняем порядок, комментарии и группы существующего списка.
BEGIN {
    while ((getline id < installed_file) > 0) {
        installed[id] = 1
        ordered[++count] = id
    }
    close(installed_file)
}

/^[[:space:]]*#/ || /^[[:space:]]*$/ { print; next }

{
    id = $1
    # Локальные расширения остаются задокументированными и на другом компьютере.
    if (id in installed || $0 ~ /# *@local([[:space:]]|$)/) print
    delete installed[id]
}

END {
    header = 0
    for (i = 1; i <= count; i++) {
        id = ordered[i]
        if (!(id in installed)) continue
        if (!header++) print "\n# Новые расширения: добавь описание и перенеси в нужную группу"
        printf "%-38s # Добавить описание\n", id
    }
}
