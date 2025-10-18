USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_CargarTodoDesdeXML_Fijo]    Script Date: 18/10/2025 02:54:11 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_CargarTodoDesdeXML_Fijo]
(
    @outResultCode INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @outResultCode = 0;

    --------------------------------------------------------------------------------
    -- RUTA FIJA DEL XML (EN EL SERVIDOR DONDE CORRE SQL SERVER)
    --------------------------------------------------------------------------------
    DECLARE @RutaConst NVARCHAR(4000) = N'C:\Temp\DatosOrdenados.xml';

    DECLARE @xml XML;

    BEGIN TRY
        /* 1) LEER ARCHIVO XML (con SQL dinámico) */
        DECLARE @sql NVARCHAR(MAX);
        DECLARE @outXML TABLE (XmlData XML);

        SET @sql = N'SELECT CONVERT(XML, BulkColumn, 2) AS XmlData
                     FROM OPENROWSET(BULK ''' + @RutaConst + ''', SINGLE_BLOB) AS X;';
        INSERT INTO @outXML EXEC sp_executesql @sql;

        SELECT TOP 1 @xml = XmlData FROM @outXML;

        IF (@xml IS NULL)
        BEGIN
            SET @outResultCode = 50001; -- No se pudo leer
            RETURN;
        END;

        /* 2) CARGA DE CATÁLOGOS + EMPLEADOS (TRANSACCIÓN ÚNICA) */
        BEGIN TRAN;

        -- Puestos (upsert por Nombre)
        ;WITH X AS
        (
            SELECT
                p.value('@Nombre','VARCHAR(64)')  AS Nombre,
                TRY_CONVERT(MONEY, p.value('@SalarioxHora','VARCHAR(32)')) AS SalarioxHora
            FROM @xml.nodes('/Datos/Puestos/Puesto') AS T(p)
        )
        UPDATE P SET P.SalarioxHora = X.SalarioxHora
        FROM dbo.Puesto P JOIN X ON P.Nombre = X.Nombre;

        ;WITH F AS
        (
            SELECT X.Nombre, X.SalarioxHora, ROW_NUMBER() OVER (ORDER BY X.Nombre) rn
            FROM (
                SELECT
                    p.value('@Nombre','VARCHAR(64)')  AS Nombre,
                    TRY_CONVERT(MONEY, p.value('@SalarioxHora','VARCHAR(32)')) AS SalarioxHora
                FROM @xml.nodes('/Datos/Puestos/Puesto') AS T(p)
            ) X
            WHERE NOT EXISTS (SELECT 1 FROM dbo.Puesto P WHERE P.Nombre = X.Nombre)
        ),
        B AS (SELECT ISNULL(MAX(Id),0) MaxId FROM dbo.Puesto)
        INSERT INTO dbo.Puesto (Id, Nombre, SalarioxHora)
        SELECT B.MaxId + F.rn, F.Nombre, F.SalarioxHora
        FROM F CROSS JOIN B;

        -- TipoEvento (upsert por Id)
        ;WITH X AS
        (
            SELECT
                TRY_CONVERT(INT, e.value('@Id','VARCHAR(16)')) AS Id,
                e.value('@Nombre','VARCHAR(64)')               AS Nombre
            FROM @xml.nodes('/Datos/TiposEvento/TipoEvento') AS T(e)
        )
        MERGE dbo.TipoEvento AS T
        USING X ON T.Id = X.Id
        WHEN MATCHED AND T.Nombre <> X.Nombre THEN UPDATE SET T.Nombre = X.Nombre
        WHEN NOT MATCHED THEN INSERT (Id, Nombre) VALUES (X.Id, X.Nombre);

        -- TipoMovimiento (upsert por Id, mapeo Crédito/Débito → 1/-1)
        ;WITH X AS
        (
            SELECT
                TRY_CONVERT(INT, m.value('@Id','VARCHAR(16)')) AS Id,
                m.value('@Nombre','VARCHAR(64)')               AS Nombre,
                CASE UPPER(m.value('@TipoAccion','VARCHAR(32)'))
                    WHEN 'CREDITO' THEN '1'
                    WHEN 'DEBITO'  THEN '-1'
                    ELSE m.value('@TipoAccion','VARCHAR(32)')
                END                                           AS TipoAccion
            FROM @xml.nodes('/Datos/TiposMovimientos/TipoMovimiento') AS T(m)
        )
        MERGE dbo.TipoMovimiento AS T
        USING X ON T.Id = X.Id
        WHEN MATCHED AND (T.Nombre <> X.Nombre OR T.TipoAccion <> X.TipoAccion)
            THEN UPDATE SET T.Nombre = X.Nombre, T.TipoAccion = X.TipoAccion
        WHEN NOT MATCHED
            THEN INSERT (Id, Nombre, TipoAccion) VALUES (X.Id, X.Nombre, X.TipoAccion);

        -- Usuarios (insert si no existe)
        ;WITH X AS
        (
            SELECT
                TRY_CONVERT(INT, u.value('@Id','VARCHAR(16)')) AS Id,
                u.value('@Nombre','VARCHAR(64)')               AS Username,
                u.value('@Pass','VARCHAR(32)')                 AS [Password]
            FROM @xml.nodes('/Datos/Usuarios/usuario') AS T(u)
        )
        INSERT INTO dbo.Usuario (Id, Username, [Password])
        SELECT X.Id, X.Username, X.[Password]
        FROM X
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Usuario U WHERE U.Id = X.Id);

        -- Catálogo Error (upsert por Codigo)
        ;WITH X AS
        (
            SELECT
                TRY_CONVERT(INT, e.value('@Codigo','VARCHAR(16)')) AS Codigo,
                e.value('@Descripcion','VARCHAR(128)')             AS Descripcion
            FROM @xml.nodes('/Datos/Error/errorCodigo') AS T(e)
        )
        UPDATE E SET E.Descripcion = X.Descripcion
        FROM dbo.[Error] E JOIN X ON X.Codigo = E.Codigo;

        ;WITH F AS
        (
            SELECT X.Codigo, X.Descripcion, ROW_NUMBER() OVER (ORDER BY X.Codigo) rn
            FROM (
                SELECT
                    TRY_CONVERT(INT, e.value('@Codigo','VARCHAR(16)')) AS Codigo,
                    e.value('@Descripcion','VARCHAR(128)')             AS Descripcion
                FROM @xml.nodes('/Datos/Error/errorCodigo') AS T(e)
            ) X
            WHERE NOT EXISTS (SELECT 1 FROM dbo.[Error] E WHERE E.Codigo = X.Codigo)
        ),
        B AS (SELECT ISNULL(MAX(Id),0) MaxId FROM dbo.[Error])
        INSERT INTO dbo.[Error] (Id, Codigo, Descripcion)
        SELECT B.MaxId + F.rn, F.Codigo, F.Descripcion
        FROM F CROSS JOIN B;

        -- Empleados (resuelve IdPuesto por Nombre)
        ;WITH EmpXml AS
        (
            SELECT
                e.value('@Puesto','VARCHAR(64)')                                  AS NombrePuesto,
                TRY_CONVERT(INT, e.value('@ValorDocumentoIdentidad','VARCHAR(32)')) AS ValorDoc,
                e.value('@Nombre','VARCHAR(64)')                                  AS Nombre,
                TRY_CONVERT(DATE, e.value('@FechaContratacion','VARCHAR(32)'))    AS FechaContratacion
            FROM @xml.nodes('/Datos/Empleados/empleado') AS T(e)
        ),
        EmpJoin AS
        (
            SELECT P.Id AS IdPuesto, X.ValorDoc, X.Nombre, X.FechaContratacion
            FROM EmpXml X
            JOIN dbo.Puesto P ON P.Nombre = X.NombrePuesto
        ),
        F AS
        (
            SELECT EJ.*, ROW_NUMBER() OVER (ORDER BY EJ.ValorDoc, EJ.Nombre) rn
            FROM EmpJoin EJ
            WHERE NOT EXISTS (SELECT 1 FROM dbo.Empleado E WHERE E.ValorDocumentoIdentidad = EJ.ValorDoc)
        ),
        B AS (SELECT ISNULL(MAX(Id),0) MaxId FROM dbo.Empleado)
        INSERT INTO dbo.Empleado (Id, IdPuesto, ValorDocumentoIdentidad, Nombre, FechaContratacion, SaldoVacaciones, EsActivo)
        SELECT B.MaxId + F.rn, F.IdPuesto, F.ValorDoc, F.Nombre, F.FechaContratacion, 0, 1
        FROM F CROSS JOIN B;

        COMMIT;

        /* 3) MOVIMIENTOS: UNO A UNO usando tu SP de negocio */
        DECLARE @Mov TABLE
        (
            rn             INT PRIMARY KEY,
            ValorDocId     INT,
            NombreTipoMov  VARCHAR(64),
            Fecha          DATE,
            Monto          INT,
            PostByUser     VARCHAR(64),
            PostInIP       VARCHAR(50),
            PostTime       DATETIME2
        );

        INSERT INTO @Mov (rn, ValorDocId, NombreTipoMov, Fecha, Monto, PostByUser, PostInIP, PostTime)
        SELECT ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS rn,
               TRY_CONVERT(INT, m.value('@ValorDocId','varchar(32)')),
               m.value('@IdTipoMovimiento','varchar(64)'),
               TRY_CONVERT(date, m.value('@Fecha','varchar(32)')),
               TRY_CONVERT(INT, m.value('@Monto','varchar(32)')),
               m.value('@PostByUser','varchar(64)'),
               m.value('@PostInIP','varchar(50)'),
               TRY_CONVERT(datetime2, m.value('@PostTime','varchar(32)'))
        FROM @xml.nodes('/Datos/Movimientos/movimiento') AS T(m);

        DECLARE @i INT = 1, @n INT = (SELECT COUNT(*) FROM @Mov);
        DECLARE @ValorDocId INT, @NombreTipoMov VARCHAR(64), @Fecha DATE, @Monto INT,
                @PostByUser VARCHAR(64), @PostInIP VARCHAR(50), @PostTime DATETIME2,
                @IdEmpleado INT, @IdTipoMovimiento INT, @rc INT,
                @ok INT = 0, @fail INT = 0;

        WHILE (@i <= @n)
        BEGIN
            SELECT @ValorDocId = ValorDocId, @NombreTipoMov = NombreTipoMov,
                   @Fecha = Fecha, @Monto = Monto, @PostByUser = PostByUser,
                   @PostInIP = PostInIP, @PostTime = PostTime
            FROM @Mov WHERE rn = @i;

            SELECT @IdEmpleado = E.Id
            FROM dbo.Empleado E
            WHERE E.ValorDocumentoIdentidad = @ValorDocId;

            SELECT @IdTipoMovimiento = TM.Id
            FROM dbo.TipoMovimiento TM
            WHERE TM.Nombre = @NombreTipoMov;

            IF @IdEmpleado IS NOT NULL AND @IdTipoMovimiento IS NOT NULL
            BEGIN
                EXEC dbo.SP_InsertarMovimiento
                     @inIdEmpleado        = @IdEmpleado,
                     @inIdTipoMovimiento  = @IdTipoMovimiento,
                     @inMonto             = @Monto,
                     @inUserName          = @PostByUser,
                     @inIP                = @PostInIP,
                     @outResultCode       = @rc OUTPUT;

                IF (@rc = 0) SET @ok += 1 ELSE SET @fail += 1;
            END
            ELSE
            BEGIN
                SET @fail += 1;
                IF OBJECT_ID('dbo.DBError','U') IS NOT NULL
                INSERT INTO dbo.DBError(UserName, Number, State, Severity, Line, [Procedure], [Message], DateTime)
                VALUES (SUSER_SNAME(), 50008, 1, 16, 1, 'SP_CargarTodoDesdeXML_Fijo',
                        CONCAT('Empleado/Tipo no resuelto. DocId=',@ValorDocId,' Tipo=',@NombreTipoMov),
                        SYSDATETIME());
            END

            SET @i += 1;
        END

        SELECT ProcesadosOK = @ok, Fallidos = @fail;
        SET @outResultCode = CASE WHEN @fail > 0 AND @ok = 0 THEN 50008 ELSE 0 END;

    END TRY
    BEGIN CATCH
        IF (XACT_STATE() <> 0) ROLLBACK;
        SET @outResultCode = 50008;
        IF OBJECT_ID('dbo.DBError','U') IS NOT NULL
        INSERT INTO dbo.DBError(UserName, Number, State, Severity, Line, [Procedure], [Message], DateTime)
        VALUES (SUSER_SNAME(), ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(),
                ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());
    END CATCH
END
GO

