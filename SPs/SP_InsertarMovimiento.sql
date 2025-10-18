USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_InsertarMovimiento]    Script Date: 18/10/2025 02:56:19 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_InsertarMovimiento]
(   @inIdEmpleado        INT
 ,  @inIdTipoMovimiento  INT
 ,  @inMonto             DECIMAL(10,2)
 ,  @inUserName          NVARCHAR(128)
 ,  @inIP                VARCHAR(45)
 ,  @outResultCode       INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET @outResultCode = 0;

    DECLARE @vEmpleadoExiste BIT
          , @vEsActivo BIT
          , @vSaldoActual DECIMAL(10,2)
          , @vAccion INT           -- 1 = suma, -1 = resta
          , @vNuevoSaldo DECIMAL(10,2)
          , @vUserId INT
          , @vNow DATETIME2(3) = SYSDATETIME();

    -- Validaciones rápidas
    IF (@inMonto IS NULL OR @inMonto <= 0)
    BEGIN
        SET @outResultCode = 50001; RETURN; -- datos inválidos
    END;

    -- Empleado
    SELECT
        @vEmpleadoExiste = CASE WHEN COUNT(1)=1 THEN 1 ELSE 0 END,
        @vEsActivo = MAX(CASE WHEN e.EsActivo = 1 THEN 1 ELSE 0 END),
        @vSaldoActual = MAX(e.SaldoVacaciones)
    FROM dbo.Empleado e
    WHERE e.Id = @inIdEmpleado;

    IF (@vEmpleadoExiste <> 1)
    BEGIN
        SET @outResultCode = 50005; RETURN; -- empleado no existe
    END;

    IF (@vEsActivo <> 1)
    BEGIN
        SET @outResultCode = 50006; RETURN; -- empleado inactivo
    END;

    -- TipoMovimiento
    SELECT @vAccion = TRY_CONVERT(INT, tm.TipoAccion)
    FROM dbo.TipoMovimiento tm
    WHERE tm.Id = @inIdTipoMovimiento;

    IF (@vAccion IS NULL OR @vAccion NOT IN (1, -1))
    BEGIN
        SET @outResultCode = 50001; RETURN; -- tipo de movimiento inválido
    END;

    -- Usuario que postea
    SELECT @vUserId = u.Id
    FROM dbo.Usuario u
    WHERE u.Username = @inUserName;

    IF (@vUserId IS NULL)
    BEGIN
        SET @outResultCode = 50001; RETURN; -- usuario no existe
    END;

    -- Cálculo de nuevo saldo
    SET @vNuevoSaldo = @vSaldoActual + (@inMonto * @vAccion);

    IF (@vNuevoSaldo < 0)
    BEGIN
        SET @outResultCode = 50007; RETURN; -- saldo negativo no permitido
    END;

    BEGIN TRY
        BEGIN TRAN;

        -- Actualizar saldo de empleado
        UPDATE dbo.Empleado
           SET SaldoVacaciones = @vNuevoSaldo
        WHERE Id = @inIdEmpleado;

        -- Insertar movimiento
        INSERT INTO dbo.Movimiento
        (   IdEmpleado
        ,   IdTipoMovimiento
        ,   Fecha
        ,   Monto
        ,   NuevoSaldo
        ,   IdPostByUser
        ,   PostInIP
        ,   PostTime
        )
        VALUES
        (   @inIdEmpleado
        ,   @inIdTipoMovimiento
        ,   @vNow
        ,   @inMonto
        ,   @vNuevoSaldo
        ,   @vUserId
        ,   @inIP
        ,   @vNow
        );

        COMMIT;
        SET @outResultCode = 0;

        -- (Opcional) devolver id del movimiento creado
        SELECT SCOPE_IDENTITY() AS IdMovimientoCreado, @vNuevoSaldo AS NuevoSaldoEmpleado;
    END TRY
    BEGIN CATCH
        IF (XACT_STATE() <> 0) ROLLBACK;

        INSERT INTO dbo.DBError (UserName, Number, State, Severity, Line, [Procedure], Message, DateTime)
        VALUES (@inUserName, ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(),
                ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());

        SET @outResultCode = 50001; -- error genérico
    END CATCH
END
GO

