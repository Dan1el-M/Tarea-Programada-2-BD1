USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_InsertarEmpleado]    Script Date: 18/10/2025 02:55:55 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


CREATE   PROCEDURE [dbo].[SP_InsertarEmpleado]
(
    @inValorDocumentoIdentidad INT,
    @inNombre                  VARCHAR(64),
    @inIdPuesto                INT,
    @inFechaContratacion       DATE,
    @inUserId                  INT,
    @inIP                      NVARCHAR(64),
    @outResultCode             INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        -- Validaciones de formato
        IF @inNombre LIKE '%[^A-Za-záéíóúÁÉÍÓÚüÜñÑ ]%'
        BEGIN
            SET @outResultCode = 50009; -- Nombre no alfabético
            RETURN;
        END

        IF TRY_CONVERT(INT, @inValorDocumentoIdentidad) IS NULL
        BEGIN
            SET @outResultCode = 50010; -- Documento no numérico
            RETURN;
        END

        -- Duplicado por documento
        IF EXISTS (SELECT 1 FROM dbo.Empleado WHERE ValorDocumentoIdentidad = @inValorDocumentoIdentidad)
        BEGIN
            SET @outResultCode = 50004;
            RETURN;
        END

        -- Obtener nuevo Id manualmente (porque no es IDENTITY)
        DECLARE @NuevoId INT = ISNULL((SELECT MAX(Id) FROM dbo.Empleado), 0) + 1;

        -- Insertar registro con valores obligatorios
        INSERT INTO dbo.Empleado (Id, IdPuesto, ValorDocumentoIdentidad, Nombre, FechaContratacion, SaldoVacaciones, EsActivo)
        VALUES (@NuevoId, @inIdPuesto, @inValorDocumentoIdentidad, @inNombre, @inFechaContratacion, 0, 1);

        -- Registrar evento en Bitácora (tipo 6)
        INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP)
        VALUES (6, CONCAT('Empleado insertado: ', @inNombre), @inUserId, @inIP);

        SET @outResultCode = 0; -- Éxito
    END TRY
    BEGIN CATCH
        SET @outResultCode = 50008; -- Error interno BD
        INSERT INTO dbo.DBError (UserName, Number, State, Severity, Line, [Procedure], Message, DateTime)
        VALUES (
            SUSER_SNAME(),
            ERROR_NUMBER(),
            ERROR_STATE(),
            ERROR_SEVERITY(),
            ERROR_LINE(),
            ERROR_PROCEDURE(),
            ERROR_MESSAGE(),
            SYSDATETIME()
        );
    END CATCH
END;
GO

