USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_Logout]    Script Date: 18/10/2025 02:57:44 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_Logout]
  @UserId      INT,
  @IP          NVARCHAR(64),
  @CodigoError INT OUTPUT
AS
BEGIN
  SET NOCOUNT ON;
  BEGIN TRY
    INSERT INTO dbo.BitacoraEvento(IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
    VALUES (4, NULL, @UserId, @IP, SYSDATETIME());
    SET @CodigoError = 0;
  END TRY
  BEGIN CATCH
    SET @CodigoError = 50008;
    DECLARE @Username NVARCHAR(50) = (SELECT TOP 1 Username FROM dbo.Usuario WHERE Id = @UserId);
    INSERT INTO dbo.DBError(UserName, Number, State, Severity, Line, [Procedure], Message, DateTime)
    VALUES(@Username, ERROR_NUMBER(), ERROR_STATE(), ERROR_SEVERITY(), ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());
  END CATCH
END
GO

