USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_BorrarEmpleadoLogico]    Script Date: 18/10/2025 02:53:20 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_BorrarEmpleadoLogico]
(   @inIdEmpleado   INT
 ,  @inUsuario      NVARCHAR(128)
 ,  @inIP           VARCHAR(45)       -- (no se usa aquí, pero se mantiene por estándar y para bitácora si la agregas)
 ,  @outResultCode  INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET @outResultCode = 0;

    -- Validaciones de existencia/estado
    IF NOT EXISTS (SELECT 1 FROM dbo.Empleado AS e WHERE e.Id = @inIdEmpleado)
    BEGIN
        SET @outResultCode = 50005; RETURN;
    END;

    IF EXISTS (SELECT 1 FROM dbo.Empleado AS e WHERE e.Id = @inIdEmpleado AND e.EsActivo = 0)
    BEGIN
        SET @outResultCode = 50006; RETURN;
    END;

    BEGIN TRY
        BEGIN TRAN;

        UPDATE e
           SET e.EsActivo = 0
        FROM dbo.Empleado AS e
        WHERE e.Id = @inIdEmpleado;

        COMMIT;
        SET @outResultCode = 0;
    END TRY
    BEGIN CATCH
        IF (XACT_STATE() <> 0) ROLLBACK;

        INSERT INTO dbo.DBError
            (UserName, Number, State, Severity, Line, [Procedure] , Message, DateTime)
        VALUES
            (@inUsuario, ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(),
             ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());

        SET @outResultCode = 50001;
    END CATCH
END
GO

