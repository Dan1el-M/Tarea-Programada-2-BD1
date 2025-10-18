USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_CheckLoginDeshabilitado]    Script Date: 18/10/2025 02:54:40 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_CheckLoginDeshabilitado]
  @Username    VARCHAR(64),
  @IP          VARCHAR(64),
  @CodigoError INT OUTPUT
AS
BEGIN
  SET NOCOUNT ON;
  BEGIN TRY
    DECLARE @IdUsuario INT;
    SELECT @IdUsuario = u.Id FROM dbo.Usuario u WHERE u.Username = @Username;

    IF @IdUsuario IS NULL
    BEGIN
      SET @CodigoError = 50001; -- Username no existe
      RETURN;
    END

    -- ¿Existe un "Login deshabilitado" reciente (últimos 10 min) para este usuario y IP?
    IF EXISTS (
      SELECT 1
      FROM dbo.BitacoraEvento b
      WHERE b.IdTipoEvento = 3      -- Login deshabilitado
        AND b.IdPostByUser = @IdUsuario
        AND b.PostInIP = @IP
        AND b.PostTime >= DATEADD(MINUTE, -10, SYSDATETIME())
    )
    BEGIN
      SET @CodigoError = 50003; -- deshabilitado
      RETURN;
    END

    SET @CodigoError = 0; -- OK
  END TRY
  BEGIN CATCH
    SET @CodigoError = 50008; -- Error BD
    INSERT INTO dbo.DBError(UserName, Number, State, Severity, Line, [Procedure], Message, DateTime)
    VALUES(@Username, ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(), ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());
  END CATCH
END
GO

