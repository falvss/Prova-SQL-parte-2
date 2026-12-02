-- Education Analytics | Gestão acadêmica
-- MySQL 8.0+ | Execute depois da carga original. Defina o filtro antes de executar as consultas.
-- Cada nível é uma perspectiva do mesmo conjunto. Não some níveis diferentes.
USE education_analytics;

-- Escolha o período: 1 = primeiro semestre, 2 = segundo, NULL = ambos.
-- Execute o SET e as cinco consultas na mesma conexão do Workbench.
SET @semestre = NULL;

-- KPI 1 | Total de matrículas
-- Vínculos aluno–curso–semestre, incluindo todos os status.
WITH base_filtrada AS (
    SELECT m.*
    FROM matriculas AS m
    WHERE @semestre IS NULL OR m.semestre = @semestre
),
recortes AS (
    SELECT 'Instituição' AS nivel,
           _utf8mb4'Geral' COLLATE utf8mb4_unicode_ci AS recorte, m.*
    FROM base_filtrada AS m
    UNION ALL
    SELECT 'Curso', CONVERT(c.nome USING utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
    JOIN cursos AS c ON c.id = m.curso_id
    UNION ALL
    SELECT 'Semestre',
           CAST(m.semestre AS CHAR CHARACTER SET utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
),
apuracao AS (
    SELECT nivel, recorte,
           COUNT(*) AS quantidade
    FROM recortes
    GROUP BY nivel, recorte
)
SELECT nivel, recorte, quantidade
FROM apuracao
ORDER BY CASE nivel WHEN 'Instituição' THEN 1 WHEN 'Semestre' THEN 2 ELSE 3 END, recorte;

-- KPI 2 | Aprovação entre avaliadas
-- Aprovadas entre matrículas com resultado acadêmico definitivo.
WITH base_filtrada AS (
    SELECT m.*
    FROM matriculas AS m
    WHERE @semestre IS NULL OR m.semestre = @semestre
),
recortes AS (
    SELECT 'Instituição' AS nivel,
           _utf8mb4'Geral' COLLATE utf8mb4_unicode_ci AS recorte, m.*
    FROM base_filtrada AS m
    UNION ALL
    SELECT 'Curso', CONVERT(c.nome USING utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
    JOIN cursos AS c ON c.id = m.curso_id
    UNION ALL
    SELECT 'Semestre',
           CAST(m.semestre AS CHAR CHARACTER SET utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
),
apuracao AS (
    SELECT nivel, recorte,
           SUM(CASE WHEN status = 'Aprovado' THEN 1 ELSE 0 END) AS quantidade,
           SUM(CASE WHEN status IN ('Aprovado', 'Reprovado') THEN 1 ELSE 0 END) AS base_calculo
    FROM recortes
    GROUP BY nivel, recorte
)
SELECT nivel, recorte, quantidade, base_calculo,
       ROUND(100.0 * quantidade / NULLIF(base_calculo, 0), 2) AS resultado_pct
FROM apuracao
ORDER BY CASE nivel WHEN 'Instituição' THEN 1 WHEN 'Semestre' THEN 2 ELSE 3 END, recorte;

-- KPI 3 | Evasão de matrículas
-- Matrículas com status Evadido sobre todos os vínculos do recorte.
WITH base_filtrada AS (
    SELECT m.*
    FROM matriculas AS m
    WHERE @semestre IS NULL OR m.semestre = @semestre
),
recortes AS (
    SELECT 'Instituição' AS nivel,
           _utf8mb4'Geral' COLLATE utf8mb4_unicode_ci AS recorte, m.*
    FROM base_filtrada AS m
    UNION ALL
    SELECT 'Curso', CONVERT(c.nome USING utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
    JOIN cursos AS c ON c.id = m.curso_id
    UNION ALL
    SELECT 'Semestre',
           CAST(m.semestre AS CHAR CHARACTER SET utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
),
apuracao AS (
    SELECT nivel, recorte,
           SUM(CASE WHEN status = 'Evadido' THEN 1 ELSE 0 END) AS quantidade,
           COUNT(*) AS base_calculo
    FROM recortes
    GROUP BY nivel, recorte
)
SELECT nivel, recorte, quantidade, base_calculo,
       ROUND(100.0 * quantidade / NULLIF(base_calculo, 0), 2) AS resultado_pct
FROM apuracao
ORDER BY CASE nivel WHEN 'Instituição' THEN 1 WHEN 'Semestre' THEN 2 ELSE 3 END, recorte;

-- KPI 4 | Alerta de frequência
-- Cursando com frequência inferior a 75% sobre cursando com frequência informada. Limiar de triagem proposto.
WITH base_filtrada AS (
    SELECT m.*
    FROM matriculas AS m
    WHERE @semestre IS NULL OR m.semestre = @semestre
),
recortes AS (
    SELECT 'Instituição' AS nivel,
           _utf8mb4'Geral' COLLATE utf8mb4_unicode_ci AS recorte, m.*
    FROM base_filtrada AS m
    UNION ALL
    SELECT 'Curso', CONVERT(c.nome USING utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
    JOIN cursos AS c ON c.id = m.curso_id
    UNION ALL
    SELECT 'Semestre',
           CAST(m.semestre AS CHAR CHARACTER SET utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
),
apuracao AS (
    SELECT nivel, recorte,
           SUM(CASE WHEN status = 'Cursando' AND frequencia_percentual < 75 THEN 1 ELSE 0 END) AS quantidade,
           SUM(CASE WHEN status = 'Cursando' AND frequencia_percentual IS NOT NULL THEN 1 ELSE 0 END) AS base_calculo
    FROM recortes
    GROUP BY nivel, recorte
)
SELECT nivel, recorte, quantidade, base_calculo,
       ROUND(100.0 * quantidade / NULLIF(base_calculo, 0), 2) AS resultado_pct
FROM apuracao
ORDER BY CASE nivel WHEN 'Instituição' THEN 1 WHEN 'Semestre' THEN 2 ELSE 3 END, recorte;

-- KPI 5 | Cobertura de bolsas
-- Vínculos com bolsa positiva sobre o total, independentemente do percentual concedido.
WITH base_filtrada AS (
    SELECT m.*
    FROM matriculas AS m
    WHERE @semestre IS NULL OR m.semestre = @semestre
),
recortes AS (
    SELECT 'Instituição' AS nivel,
           _utf8mb4'Geral' COLLATE utf8mb4_unicode_ci AS recorte, m.*
    FROM base_filtrada AS m
    UNION ALL
    SELECT 'Curso', CONVERT(c.nome USING utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
    JOIN cursos AS c ON c.id = m.curso_id
    UNION ALL
    SELECT 'Semestre',
           CAST(m.semestre AS CHAR CHARACTER SET utf8mb4) COLLATE utf8mb4_unicode_ci, m.*
    FROM base_filtrada AS m
),
apuracao AS (
    SELECT nivel, recorte,
           SUM(CASE WHEN bolsa_percentual > 0 THEN 1 ELSE 0 END) AS quantidade,
           COUNT(*) AS base_calculo
    FROM recortes
    GROUP BY nivel, recorte
)
SELECT nivel, recorte, quantidade, base_calculo,
       ROUND(100.0 * quantidade / NULLIF(base_calculo, 0), 2) AS resultado_pct
FROM apuracao
ORDER BY CASE nivel WHEN 'Instituição' THEN 1 WHEN 'Semestre' THEN 2 ELSE 3 END, recorte;