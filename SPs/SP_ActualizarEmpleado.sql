USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_ActualizarEmpleado]    Script Date: 18/10/2025 02:51:06 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_ActualizarEmpleado]
    @inEmpleadoId              INT,
    @inValorDocumentoIdentidad VARCHAR(64),
    @inNombre                  VARCHAR(64),
    @inIdPuesto                INT,
    @inUserId                  INT,
    @inIP                      VARCHAR(64),
    @outResultCode             INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @descError VARCHAR(4000);
    DECLARE @prevDoc VARCHAR(64), @prevNombre VARCHAR(64), @prevPuestoId INT, @prevSaldo DECIMAL(18,2);

    BEGIN TRY
        -- Cargar valores previos
        SELECT
            @prevDoc     = e.ValorDocumentoIdentidad,
            @prevNombre  = e.Nombre,
            @prevPuestoId= e.IdPuesto,
            @prevSaldo   = e.SaldoVacaciones
        FROM dbo.Empleado AS e
        WHERE e.Id = @inEmpleadoId;

        -- Validaciones
        IF (@inNombre LIKE N'%[^A-Za-zÁÉÍÓÚáéíóúÑñ ]%')
        BEGIN
            SET @outResultCode = 50009;
            SET @descError = (SELECT TOP 1 Descripcion FROM dbo.Error WHERE Codigo = 50009);
            INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
            VALUES (7, CONCAT(@descError, N' | DocIdNuevo=', @inValorDocumentoIdentidad, N' | NombreNuevo=', @inNombre, N' | PuestoNuevoId=', @inIdPuesto,
                              N' | DocIdPrevio=', @prevDoc, N' | NombrePrevio=', @prevNombre, N' | PuestoPrevioId=', @prevPuestoId, N' | Saldo=', @prevSaldo),
                    @inUserId, @inIP, SYSDATETIME());
            RETURN;
        END

        IF (@inValorDocumentoIdentidad LIKE N'%[^0-9]%')
        BEGIN
            SET @outResultCode = 50010;
            SET @descError = (SELECT TOP 1 Descripcion FROM dbo.Error WHERE Codigo = 50010);
            INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
            VALUES (7, CONCAT(@descError, N' | DocIdNuevo=', @inValorDocumentoIdentidad, N' | NombreNuevo=', @inNombre, N' | PuestoNuevoId=', @inIdPuesto,
                              N' | DocIdPrevio=', @prevDoc, N' | NombrePrevio=', @prevNombre, N' | PuestoPrevioId=', @prevPuestoId, N' | Saldo=', @prevSaldo),
                    @inUserId, @inIP, SYSDATETIME());
            RETURN;
        END

        IF EXISTS (SELECT 1 FROM dbo.Empleado AS e WHERE e.ValorDocumentoIdentidad = @inValorDocumentoIdentidad AND e.Id <> @inEmpleadoId AND e.EsActivo = 1)
        BEGIN
            SET @outResultCode = 50006; -- Doc duplicado en update
            SET @descError = (SELECT TOP 1 Descripcion FROM dbo.Error WHERE Codigo = 50006);
            INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
            VALUES (7, CONCAT(@descError, N' | DocIdNuevo=', @inValorDocumentoIdentidad, N' | NombreNuevo=', @inNombre, N' | PuestoNuevoId=', @inIdPuesto,
                              N' | DocIdPrevio=', @prevDoc, N' | NombrePrevio=', @prevNombre, N' | PuestoPrevioId=', @prevPuestoId, N' | Saldo=', @prevSaldo),
                    @inUserId, @inIP, SYSDATETIME());
            RETURN;
        END

        IF EXISTS (SELECT 1 FROM dbo.Empleado AS e WHERE e.Nombre = @inNombre AND e.Id <> @inEmpleadoId AND e.EsActivo = 1)
        BEGIN
            SET @outResultCode = 50007; -- Nombre duplicado en update
            SET @descError = (SELECT TOP 1 Descripcion FROM dbo.Error WHERE Codigo = 50007);
            INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
            VALUES (7, CONCAT(@descError, N' | DocIdNuevo=', @inValorDocumentoIdentidad, N' | NombreNuevo=', @inNombre, N' | PuestoNuevoId=', @inIdPuesto,
                              N' | DocIdPrevio=', @prevDoc, N' | NombrePrevio=', @prevNombre, N' | PuestoPrevioId=', @prevPuestoId, N' | Saldo=', @prevSaldo),
                    @inUserId, @inIP, SYSDATETIME());
            RETURN;
        END

        BEGIN TRAN;

        UPDATE dbo.Empleado
        SET
            ValorDocumentoIdentidad = @inValorDocumentoIdentidad,
            Nombre                  = @inNombre,
            IdPuesto                = @inIdPuesto
        WHERE Id = @inEmpleadoId;

        COMMIT;

        INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
        VALUES (8, CONCAT(N'DocIdPrevio=', @prevDoc, N' | NombrePrevio=', @prevNombre, N' | PuestoPrevioId=', @prevPuestoId,
                          N' | DocIdNuevo=', @inValorDocumentoIdentidad, N' | NombreNuevo=', @inNombre, N' | PuestoNuevoId=', @inIdPuesto,
                          N' | Saldo=', @prevSaldo),
                @inUserId, @inIP, SYSDATETIME());

        SET @outResultCode = 0;
    END TRY
    BEGIN CATCH
        IF (XACT_STATE() <> 0) ROLLBACK;

        SET @outResultCode = 50008;
        INSERT INTO dbo.DBError (UserName, Number, State, Severity, Line, [Procedure], [Message], DateTime)
        VALUES (CONVERT(NVARCHAR(50), @inUserId), ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(), ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());

        SET @descError = (SELECT TOP 1 Descripcion FROM dbo.Error WHERE Codigo = 50008);
        INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
        VALUES (7, CONCAT(@descError, N' | DocIdPrevio=', @prevDoc, N' | NombrePrevio=', @prevNombre, N' | PuestoPrevioId=', @prevPuestoId, N' | Saldo=', @prevSaldo),
                @inUserId, @inIP, SYSDATETIME());
    END CATCH
END
GO

