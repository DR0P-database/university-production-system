# https://playground.structurizr.com/
workspace "University Production System" "C4-модель университетской системы" {
    model {
        user = person "Пользователь API" "Получает JWT и отправляет запросы и запросы отчётов через HTTP-клиент."
        docker = softwareSystem "Запуск генератора (Docker)" "Запускает контейнер генератора данных через Docker Compose с параметрами из .env." "External"

        university = softwareSystem "University Production System" "Учебная структура, студенты, расписание, посещаемость, отчёты и генерация данных." {
            gateway = container "API Gateway" "Выдаёт и проверяет JWT, маршрутизирует запросы в сервисы и объединяет OpenAPI." "FastAPI"

            academic = container "Academic Service" "Управляет учебной структурой, специальностями, курсами, лекциями и материалами." "FastAPI" {
                academicApi = component "Academic API Router" "REST-эндпоинты структуры, курсов, лекций, материалов, поиска и графа." "FastAPI APIRouter"
                academicRepo = component "Academic DB Layer" "ORM-модели и асинхронные сессии PostgreSQL." "SQLAlchemy / asyncpg"
                contentStore = component "Material Content Store" "Чтение и запись текстов и метаданных материалов в MongoDB." "PyMongo"
                searchStore = component "Lecture Search Store" "Индексация и морфологический поиск по лекциям и материалам." "Elasticsearch client"
                academicGraph = component "Academic Graph Store" "Синхронизация и чтение учебного графа в Neo4j." "Neo4j async driver"
            }

            student = container "Student Service" "Управляет группами и студентами, кэширует карточки и синхронизирует граф." "FastAPI"
            schedule = container "Schedule Service" "Управляет расписанием занятий и графом расписания." "FastAPI"
            attendance = container "Attendance Service" "Управляет партиционированным журналом отметок посещаемости." "FastAPI"

            reports = container "Report Service — ЛР1" "Формирует рейтинг минимальной посещаемости лекций по термину и периоду." "FastAPI"
            roomReports = container "Room Report Service — ЛР2" "Рассчитывает вместимость аудиторий и технические требования занятий курса." "FastAPI"
            groupHoursReports = container "Group Hours Report Service — ЛР3" "Рассчитывает запланированные и посещённые академические часы группы." "FastAPI"

            generator = container "Data Generator (Docker)" "Генератор демонстрационных данных и проверка консистентности всех хранилищ через API (запускается через Docker)." "Python / httpx (Docker)" "Tool" {
                generatorConfig = component "Generator Config" "Читает параметры генерации и адреса сервисов из окружения." "Python dataclass"
                generatorApi = component "Service API Client" "Асинхронный HTTP-клиент с ограничением параллелизма и пагинацией." "httpx.AsyncClient"
                dataGenerator = component "DataGenerator" "Идемпотентно создаёт структуру, курсы, лекции, материалы, группы, студентов, расписание и посещаемость." "Python async"
                dataVerifier = component "DataVerifier" "Проверяет объёмы данных, Elasticsearch-поиск, Redis-кэш и граф Neo4j." "Python async"
            }

            academicDb = container "academic_db" "Учебная структура и ссылки на материалы." "PostgreSQL" "Database"
            studentDb = container "student_db" "Группы и студенты." "PostgreSQL" "Database"
            scheduleDb = container "schedule_db" "Расписание занятий." "PostgreSQL" "Database"
            attendanceDb = container "attendance_db" "Отметки посещаемости (партиции по неделям)." "PostgreSQL" "Database"
            mongo = container "MongoDB" "Содержимое материалов и метаданные." "MongoDB" "Database"
            search = container "Elasticsearch" "Полнотекстовый индекс описаний и материалов с русским анализатором." "Elasticsearch" "Database"
            redis = container "Redis" "Кэш студентов по номеру билета." "Redis" "Database"
            neo = container "Neo4j" "Граф учебной структуры, групп, студентов и расписания." "Neo4j" "Database"
        }

        # Взаимодействие пользователя и Docker
        user -> gateway "Получает JWT и вызывает API с Bearer token" "HTTP/JSON"
        docker -> generatorConfig "Передаёт параметры генерации" "Docker Compose / Env"
        docker -> dataGenerator "Запускает генерацию данных" "Docker Compose"
        docker -> dataVerifier "Запускает проверку консистентности данных" "Docker Compose"

        # Маршрутизация через API Gateway
        gateway -> academicApi "Передаёт запросы учебной структуры и поиска" "HTTP/JSON"
        gateway -> student "Передаёт запросы студентов и групп" "HTTP/JSON"
        gateway -> schedule "Передаёт запросы расписания" "HTTP/JSON"
        gateway -> attendance "Передаёт запросы посещаемости" "HTTP/JSON"
        gateway -> reports "Передаёт запрос ЛР1 после проверки JWT" "HTTP/JSON"
        gateway -> roomReports "Передаёт запрос ЛР2 после проверки JWT" "HTTP/JSON"
        gateway -> groupHoursReports "Передаёт запрос ЛР3 после проверки JWT" "HTTP/JSON"

        # Сервисы отчётов (ЛР1, ЛР2, ЛР3)
        reports -> academicApi "Ищет лекции по термину или фразе и получает карточки" "HTTP/JSON"
        reports -> student "Получает группы и студентов" "HTTP/JSON"
        reports -> schedule "Получает проведённые занятия" "HTTP/JSON"
        reports -> attendance "Получает отметки посещаемости" "HTTP/JSON"

        roomReports -> academicApi "Получает курс, занятия и технические требования" "HTTP/JSON"
        roomReports -> student "Получает группы набора и активных студентов" "HTTP/JSON"
        roomReports -> schedule "Получает занятия по календарному году" "HTTP/JSON"

        groupHoursReports -> academicApi "Получает курсы и лекции с тегом спецдисциплины" "HTTP/JSON"
        groupHoursReports -> student "Получает карточку группы и студентов" "HTTP/JSON"
        groupHoursReports -> schedule "Получает расписание группы" "HTTP/JSON"
        groupHoursReports -> attendance "Получает отметки по завершённым занятиям" "HTTP/JSON"

        # Генерация и проверка данных (Data Generator)
        dataGenerator -> generatorConfig "Читает настройки объёмов и дат"
        dataVerifier -> generatorConfig "Читает ожидаемые объёмы"
        dataGenerator -> generatorApi "Отправляет запросы создания данных"
        dataVerifier -> generatorApi "Отправляет запросы проверки данных"
        generatorApi -> academicApi "Создаёт и проверяет структуру, курсы, лекции, материалы, ES и Neo4j" "HTTP/JSON"
        generatorApi -> student "Создаёт и проверяет группы, студентов, Redis и Neo4j" "HTTP/JSON"
        generatorApi -> schedule "Создаёт и проверяет расписание и Neo4j" "HTTP/JSON"
        generatorApi -> attendance "Создаёт и проверяет отметки посещаемости" "HTTP/JSON"

        # Межсервисные проверки целостности
        student -> academicApi "Проверяет кафедры и специальности" "HTTP/JSON"
        schedule -> academicApi "Проверяет лекции и курсы" "HTTP/JSON"
        schedule -> student "Проверяет группы" "HTTP/JSON"
        attendance -> schedule "Получает данные занятия" "HTTP/JSON"
        attendance -> student "Получает данные студента" "HTTP/JSON"

        # Внутренние связи Academic Service и его хранилища
        academicApi -> academicRepo "Читает и сохраняет сущности"
        academicApi -> contentStore "Сохраняет и читает тексты материалов"
        academicApi -> searchStore "Индексирует и ищет лекции"
        academicApi -> academicGraph "Синхронизирует и читает граф"
        academicRepo -> academicDb "Читает и изменяет учебные данные" "SQL"
        contentStore -> mongo "Читает и изменяет содержимое материалов" "MongoDB protocol"
        searchStore -> search "Обновляет индекс и выполняет поиск" "HTTP"
        academicGraph -> neo "Обновляет и читает учебную структуру" "Bolt"

        # Остальные сервисы и их хранилища
        student -> studentDb "Читает и изменяет студентов и группы" "SQL"
        schedule -> scheduleDb "Читает и изменяет расписание" "SQL"
        attendance -> attendanceDb "Читает и изменяет посещаемость" "SQL"
        student -> redis "Читает и обновляет кэш" "Redis protocol"
        student -> neo "Обновляет и читает группы и студентов" "Bolt"
        schedule -> neo "Обновляет и читает расписание" "Bolt"
    }

    views {
        systemContext university "Context" {
            title "C4 Level 1 — Контекст системы"
            include *
            autoLayout lr
        }

        container university "APIandServicesContainers" {
            title "C4 Level 2 — Контейнеры: API Gateway, сервисы, отчёты и генерация данных"
            include user docker gateway reports roomReports groupHoursReports generator academic student schedule attendance
            autoLayout lr
        }

        container university "ServicesAndDatabases" {
            title "C4 Level 2 — Контейнеры: все сервисы, генератор данных и хранилища"
            include *
            autoLayout lr
        }

        component academic "AcademicComponents" {
            title "C4 Level 3 — Компоненты Academic Service"
            include *
            autoLayout lr
        }

        component generator "GeneratorComponents" {
            title "C4 Level 3 — Компоненты Data Generator"
            include *
            autoLayout lr
        }

        styles {
            element "Person" {
                shape Person
                background #08427b
                color #ffffff
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "External" {
                background #999999
                color #ffffff
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "Component" {
                background #85bbf0
                color #000000
            }
            element "Tool" {
                background #2e7d32
                color #ffffff
            }
            element "Database" {
                shape Cylinder
                background #438dd5
                color #ffffff
            }
        }
    }
}
