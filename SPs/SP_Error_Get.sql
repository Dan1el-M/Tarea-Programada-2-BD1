USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_Error_Get]    Script Date: 18/10/2025 02:55:30 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_Error_Get]
(   @inCodigo        INT
 ,  @inUserName      NVARCHAR(128) = NULL
 ,  @outResultCode   INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET @outResultCode = 0;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM dbo.Error WITH (NOLOCK) WHERE Codigo = @inCodigo)
        BEGIN
            SET @outResultCode = 50001; -- código no existe en catálogo
            RETURN;
        END;

        SELECT
              e.Id
            , e.Codigo
            , e.Descripcion
        FROM dbo.Error AS e WITH (NOLOCK)
        WHERE e.Codigo = @inCodigo;

        SET @outResultCode = 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.DBError (UserName, Number, State, Severity, Line, [Procedure], Message, DateTime)
        VALUES (COALESCE(@inUserName, N'spError_Get'), ERROR_NUMBER(), ERROR_STATE(),
                ERROR_SEVERITY(), ERROR_LINE(), ERROR_PROCEDURE(), ERROR_MESSAGE(), SYSDATETIME());

        SET @outResultCode = 50001;
    END CATCH
END
GO

