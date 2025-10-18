USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_ListarMovimientosPorEmpleado]    Script Date: 18/10/2025 02:57:00 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_ListarMovimientosPorEmpleado]
(   @inIdEmpleado   INT
 ,  @outResultCode  INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET @outResultCode = 0;

    -- Validar existencia de empleado
    IF NOT EXISTS (SELECT 1 FROM dbo.Empleado e WHERE e.Id = @inIdEmpleado)
    BEGIN
        SET @outResultCode = 50005; -- empleado no existe
        RETURN;
    END;

    BEGIN TRY
        -- Solo lectura; no se requiere transacción
        SELECT
              m.Id                   AS IdMovimiento
            , m.Fecha
            , tm.Id                  AS IdTipoMovimiento
            , tm.Nombre              AS TipoMovimiento
            , m.Monto
            , m.NuevoSaldo
            , u.Username             AS PostByUser
            , m.PostInIP
            , m.PostTime
        FROM dbo.Movimiento   AS m
        INNER JOIN dbo.TipoMovimiento AS tm ON tm.Id = m.IdTipoMovimiento
        LEFT  JOIN dbo.Usuario        AS u  ON u.Id  = m.IdPostByUser
        WHERE m.IdEmpleado = @inIdEmpleado
        ORDER BY m.Fecha DESC;

        SET @outResultCode = 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.DBError (UserName, Number, State, Severity, Line, [Procedure], Message, DateTime)
        VALUES (N'SP_ListarMovimientosPorEmpleado', ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(),
                ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());

        SET @outResultCode = 50001; -- error genérico
    END CATCH
END
GO

