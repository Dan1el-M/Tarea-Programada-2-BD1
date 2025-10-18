USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_ListarEmpleados]    Script Date: 18/10/2025 02:56:37 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_ListarEmpleados]
(   @inFiltro        NVARCHAR(100) = NULL
 ,  @outResultCode   INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @vSoloLetras BIT = 0
          , @vSoloNumeros BIT = 0;

    SET @outResultCode = 0;

    -- Normalización
    SET @inFiltro = LTRIM(RTRIM(@inFiltro));

    -- Detección de patrón
    IF (@inFiltro IS NULL OR @inFiltro = N'')
    BEGIN
        SET @vSoloLetras = 0;
        SET @vSoloNumeros = 0;
    END
    ELSE
    BEGIN
        IF (@inFiltro NOT LIKE N'%[^0-9]%')
            SET @vSoloNumeros = 1;

        IF (@inFiltro NOT LIKE N'%[^A-Za-zÁÉÍÓÚáéíóúÑñ ]%')
            SET @vSoloLetras = 1;
    END

    BEGIN TRY
        -- Sin transacción (solo lectura)
        SELECT
              e.Id
            , e.ValorDocumentoIdentidad
            , e.Nombre
            , e.IdPuesto
            , p.Nombre    AS NombrePuesto
            , e.SaldoVacaciones
            , e.EsActivo
        FROM dbo.Empleado AS e
        INNER JOIN dbo.Puesto   AS p ON p.Id = e.IdPuesto
        WHERE
            (e.EsActivo = 1)
        AND (
                (@inFiltro IS NULL OR @inFiltro = N'')
             OR (@vSoloLetras = 1  AND e.Nombre LIKE N'%' + @inFiltro + N'%')
             OR (@vSoloNumeros = 1 AND e.ValorDocumentoIdentidad = @inFiltro)
            )
        ORDER BY
            e.Nombre ASC;

        SET @outResultCode = 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.DBError
        (   DateTime,[Procedure], Message, Number, Severity, State, Line )
        VALUES
        (   SYSDATETIME()
          , ERROR_PROCEDURE()
          , ERROR_MESSAGE()
          , ERROR_NUMBER()
          , ERROR_SEVERITY()
          , ERROR_STATE()
          , ERROR_LINE()
        );

        SET @outResultCode = 50001;
    END CATCH
END
GO

