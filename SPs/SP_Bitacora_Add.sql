USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_Bitacora_Add]    Script Date: 18/10/2025 02:52:50 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_Bitacora_Add]
(   @inIdTipoEvento   INT
 ,  @inDescripcion    NVARCHAR(500)
 ,  @inUserName       NVARCHAR(128)
 ,  @inIP             VARCHAR(45)
 ,  @outResultCode    INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET @outResultCode = 0;

    DECLARE @vUserId INT,
            @vNow    DATETIME2(3) = SYSDATETIME();

    -- Validaciones
    IF NOT EXISTS (SELECT 1 FROM dbo.TipoEvento WITH (NOLOCK) WHERE Id = @inIdTipoEvento)
    BEGIN
        SET @outResultCode = 50001; -- datos inválidos (tipo evento no existe)
        RETURN;
    END;

    SELECT @vUserId = u.Id
    FROM dbo.Usuario AS u WITH (NOLOCK)
    WHERE u.Username = @inUserName;

    IF (@vUserId IS NULL)
    BEGIN
        SET @outResultCode = 50001; -- usuario no existe
        RETURN;
    END;

    BEGIN TRY
        BEGIN TRAN;

        INSERT INTO dbo.BitacoraEvento
        (   idTipoEvento
        ,   Descripcion
        ,   IdPostByUser
        ,   PostInIP
        ,   PostTime
        )
        VALUES
        (   @inIdTipoEvento
        ,   @inDescripcion
        ,   @vUserId
        ,   @inIP
        ,   @vNow
        );

        COMMIT;
        SET @outResultCode = 0;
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

