USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_ConsultarEmpleado]    Script Date: 18/10/2025 02:55:09 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_ConsultarEmpleado]
    @inEmpleadoId   INT,
    @outResultCode  INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        SELECT
            e.Id,
            e.ValorDocumentoIdentidad,
            e.Nombre,
            p.Nombre AS NombrePuesto,
            e.SaldoVacaciones,
            e.EsActivo,
            e.FechaContratacion
        FROM dbo.Empleado AS e
        INNER JOIN dbo.Puesto AS p ON p.Id = e.IdPuesto
        WHERE e.Id = @inEmpleadoId;

        SET @outResultCode = 0;
    END TRY
    BEGIN CATCH
        SET @outResultCode = 50008;
        INSERT INTO dbo.DBError (UserName, Number, State, Severity, Line, [Procedure], [Message], DateTime)
        VALUES (NULL, ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(), ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());
    END CATCH
END
GO

