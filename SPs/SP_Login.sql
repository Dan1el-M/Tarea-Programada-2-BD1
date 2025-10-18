USE [Tarea 2 BD1]
GO

/****** Object:  StoredProcedure [dbo].[SP_Login]    Script Date: 18/10/2025 02:57:26 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[SP_Login]
(
    @Username        VARCHAR(64),
    @Password        VARCHAR(32),
    @IP              VARCHAR(64),
    @UserId          INT OUTPUT,
    @CodigoError     INT OUTPUT,
    @TiempoRestante  INT OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @Ahora DATETIME2 = SYSDATETIME();
        DECLARE @Hace2 DATETIME2 = DATEADD(MINUTE, -2, @Ahora);

        SET @TiempoRestante = 0;
        SET @UserId = NULL;

        -- 1️⃣ Si esta IP está bloqueada actualmente
        DECLARE @UltimoBloqueo DATETIME2;
        SELECT TOP 1 @UltimoBloqueo = b.PostTime
        FROM dbo.BitacoraEvento b
        WHERE b.IdTipoEvento = 3
          AND b.PostInIP = @IP
          AND b.PostTime >= @Hace2
        ORDER BY b.PostTime DESC;

        IF @UltimoBloqueo IS NOT NULL
        BEGIN
            DECLARE @MinTranscurridos INT = DATEDIFF(MINUTE, @UltimoBloqueo, @Ahora);
            SET @TiempoRestante = CASE WHEN 2 - @MinTranscurridos < 0 THEN 0 ELSE 2 - @MinTranscurridos END;
            SET @CodigoError = 50003;
            RETURN;
        END

        -- 2️⃣ Buscar usuario
        SELECT @UserId = Id FROM dbo.Usuario WHERE Username = @Username;
        IF @UserId IS NULL
        BEGIN
            SET @CodigoError = 50001; -- usuario no existe
            RETURN;
        END

        -- 3️⃣ Validar contraseña
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE Id = @UserId AND [Password] = @Password)
        BEGIN
            -- Registrar intento fallido (evento 2)
            INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
            VALUES (2, CONCAT('Login fallido para ', @Username, ' desde ', @IP), @UserId, @IP, @Ahora);

            -- Contar cuántos fallos lleva esta IP
            IF (
                SELECT COUNT(*) 
                FROM dbo.BitacoraEvento b
                WHERE b.IdTipoEvento = 2
                  AND b.PostInIP = @IP
                  AND b.PostTime >= @Hace2
            ) >= 5
            BEGIN
                -- Bloquear la IP (evento 3)
                INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
                VALUES (3, 'IP bloqueada (≥5 fallos en 2 min)', @UserId, @IP, @Ahora);
                SET @CodigoError = 50003;
                SET @TiempoRestante = 2;
                RETURN;
            END

            SET @CodigoError = 50002; -- contraseña incorrecta
            RETURN;
        END

        -- 4️⃣ Login exitoso: limpiar historial o registrar éxito
        INSERT INTO dbo.BitacoraEvento (IdTipoEvento, Descripcion, IdPostByUser, PostInIP, PostTime)
        VALUES (1, CONCAT('Login exitoso desde ', @IP), @UserId, @IP, @Ahora);

        SET @CodigoError = 0;
    END TRY
    BEGIN CATCH
        SET @CodigoError = 50008;
    END CATCH
END;
GO

