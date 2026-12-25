import Foundation

/// Cartas provisionales, en español e inglés, con el contenido que exige PLAN.md 7.
/// Las definitivas son los 20 ficheros de plantilla del núcleo (T04), que revisa Legal.
enum CartasProvisionales {
    private static func fecha(_ d: Date, idioma: String) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: idioma == "en" ? "en_GB" : "es_ES")
        f.dateStyle = .long
        f.timeStyle = .none
        return f.string(from: d)
    }

    private static func identificacion(_ p: FichaPerfil, en: Bool) -> String {
        var lineas: [String] = []
        lineas.append((en ? "Name: " : "Nombre: ") + p.nombre)
        if !p.correo.isEmpty { lineas.append((en ? "Email: " : "Correo electrónico: ") + p.correo) }
        if !p.direccion.isEmpty { lineas.append((en ? "Address: " : "Dirección: ") + p.direccion) }
        if !p.otrosDatos.isEmpty { lineas.append((en ? "Other details: " : "Otros datos: ") + p.otrosDatos) }
        return lineas.joined(separator: "\n")
    }

    static func carta(_ c: ContextoCarta) -> Carta {
        c.idioma == "en" ? ingles(c) : espanol(c)
    }

    // MARK: Español (trato de usted)

    private static func espanol(_ c: ContextoCarta) -> Carta {
        let uk = c.regimen == .ukGDPR
        let norma = uk ? "UK GDPR" : "RGPD"
        let normaLarga = uk
            ? "el Reglamento General de Protección de Datos del Reino Unido (UK GDPR)"
            : "el Reglamento (UE) 2016/679, General de Protección de Datos (RGPD)"
        let art = c.derecho.articulo
        let nombreDerecho: String
        let peticion: String
        switch c.derecho {
        case .acceso:
            nombreDerecho = "derecho de acceso"
            peticion = """
            Les pido que me confirmen si tratan datos personales míos y, en ese caso, que me faciliten:

            - una copia de mis datos personales;
            - los fines del tratamiento y las categorías de datos tratados;
            - los destinatarios o categorías de destinatarios a los que se han comunicado o se comunicarán;
            - el plazo previsto de conservación o los criterios para determinarlo;
            - el origen de los datos, si no los obtuvieron de mí;
            - si existen decisiones automatizadas, incluida la elaboración de perfiles, y la lógica aplicada;
            - las garantías aplicadas si mis datos se transfieren a un tercer país.
            """
        case .rectificacion:
            nombreDerecho = "derecho de rectificación"
            peticion = """
            Les pido que rectifiquen el siguiente dato personal, que es inexacto:

            Dato incorrecto: \(c.datoIncorrecto)
            Dato correcto: \(c.datoCorrecto)

            Les pido también que comuniquen la rectificación a los destinatarios a los que hayan comunicado ese dato (artículo 19) y que me confirmen por escrito que lo han hecho.
            """
        case .supresion:
            nombreDerecho = "derecho de supresión"
            let que = c.suprimirTodo
                ? "Les pido que supriman todos los datos personales míos que traten."
                : "Les pido que supriman los siguientes datos personales míos:\n\n\(c.datosASuprimir)"
            peticion = """
            \(que)

            Si el tratamiento se basaba en mi consentimiento, lo retiro con este escrito. Les pido también que comuniquen la supresión a los destinatarios a los que hayan comunicado mis datos (artículo 19) y que me confirmen por escrito que lo han hecho.
            """
        case .oposicion:
            nombreDerecho = "derecho de oposición"
            if c.publicidadDirecta {
                peticion = """
                Me opongo a que traten mis datos personales con fines de mercadotecnia directa, incluida la elaboración de perfiles relacionada con ella (artículo 21, apartados 2 y 3). Les pido que dejen de hacerlo y que me lo confirmen por escrito.
                """
            } else {
                let motivo = c.motivo.isEmpty ? "" : "\n\nMotivo: \(c.motivo)"
                peticion = """
                Me opongo, por motivos relacionados con mi situación particular, al tratamiento de mis datos personales (artículo 21, apartado 1).\(motivo)

                Les pido que dejen de tratarlos y que me lo confirmen por escrito.
                """
            }
        }
        let plazo = uk
            ? "Les recuerdo que deben responder en el plazo de un mes y que, con carácter general, la respuesta es gratuita."
            : "Les recuerdo que deben responder en el plazo de un mes desde la recepción de esta solicitud (artículo 12, apartado 3) y que, con carácter general, la respuesta es gratuita (artículo 12, apartado 5)."
        let marcas = c.marcas.isEmpty ? "" : " Esta solicitud abarca también sus marcas \(c.marcas.joined(separator: ", "))."
        var cabecera = [fecha(c.fecha, idioma: "es"), "", c.destinatarioNombre]
        if !c.destinatarioDireccion.isEmpty { cabecera.append(c.destinatarioDireccion) }
        let cuerpo = """
        \(cabecera.joined(separator: "\n"))

        A la atención del responsable del tratamiento o de su delegado de protección de datos:

        Les escribo para ejercer mi \(nombreDerecho), conforme al artículo \(art) de \(normaLarga).\(marcas)

        \(peticion)

        Para que puedan identificarme:

        \(identificacion(c.remitente, en: false))

        \(plazo)

        Atentamente,

        \(c.remitente.nombre)
        """
        return Carta(asunto: "Ejercicio del \(nombreDerecho) (artículo \(art) del \(norma))", cuerpo: cuerpo)
    }

    // MARK: Inglés

    private static func ingles(_ c: ContextoCarta) -> Carta {
        let uk = c.regimen == .ukGDPR
        let norma = uk ? "UK GDPR" : "GDPR"
        let normaLarga = uk
            ? "the UK General Data Protection Regulation (UK GDPR)"
            : "the General Data Protection Regulation, Regulation (EU) 2016/679 (GDPR)"
        let art = c.derecho.articulo
        let nombreDerecho: String
        let asunto: String
        let peticion: String
        switch c.derecho {
        case .acceso:
            nombreDerecho = "right of access"
            asunto = "Subject access request"
            peticion = """
            Please confirm whether you process personal data about me and, if you do, provide me with:

            - a copy of my personal data;
            - the purposes of the processing and the categories of data concerned;
            - the recipients or categories of recipients to whom the data have been or will be disclosed;
            - the period for which the data will be stored, or the criteria used to determine it;
            - the source of the data, if you did not collect them from me;
            - whether any automated decision-making, including profiling, takes place, and the logic involved;
            - the safeguards applied if my data are transferred to a third country.
            """
        case .rectificacion:
            nombreDerecho = "right to rectification"
            asunto = "Request to rectify personal data"
            peticion = """
            Please rectify the following personal data, which are inaccurate:

            Incorrect: \(c.datoIncorrecto)
            Correct: \(c.datoCorrecto)

            Please also tell any recipients to whom you have disclosed the data about the rectification (Article 19) and confirm to me in writing that you have done so.
            """
        case .supresion:
            nombreDerecho = "right to erasure"
            asunto = "Request to erase personal data"
            let que = c.suprimirTodo
                ? "Please erase all the personal data you hold about me."
                : "Please erase the following personal data about me:\n\n\(c.datosASuprimir)"
            peticion = """
            \(que)

            If the processing was based on my consent, I withdraw it with this letter. Please also tell any recipients to whom you have disclosed my data about the erasure (Article 19) and confirm to me in writing that you have done so.
            """
        case .oposicion:
            nombreDerecho = "right to object"
            asunto = "Objection to the processing of personal data"
            if c.publicidadDirecta {
                peticion = """
                I object to the processing of my personal data for direct marketing purposes, including any related profiling (Article 21(2) and (3)). Please stop and confirm to me in writing that you have done so.
                """
            } else {
                let motivo = c.motivo.isEmpty ? "" : "\n\nGrounds: \(c.motivo)"
                peticion = """
                I object, on grounds relating to my particular situation, to the processing of my personal data (Article 21(1)).\(motivo)

                Please stop processing them and confirm to me in writing that you have done so.
                """
            }
        }
        let plazo = uk
            ? "Please note that you must respond within one month and that, as a general rule, the response is free of charge."
            : "Please note that you must respond within one month of receiving this request (Article 12(3)) and that, as a general rule, the response is free of charge (Article 12(5))."
        let marcas = c.marcas.isEmpty ? "" : " This request also covers your brands \(c.marcas.joined(separator: ", "))."
        var cabecera = [fecha(c.fecha, idioma: "en"), "", c.destinatarioNombre]
        if !c.destinatarioDireccion.isEmpty { cabecera.append(c.destinatarioDireccion) }
        let cuerpo = """
        \(cabecera.joined(separator: "\n"))

        For the attention of the data controller or its data protection officer:

        I am writing to exercise my \(nombreDerecho) under Article \(art) of \(normaLarga).\(marcas)

        \(peticion)

        So that you can identify me:

        \(identificacion(c.remitente, en: true))

        \(plazo)

        Yours faithfully,

        \(c.remitente.nombre)
        """
        return Carta(asunto: "\(asunto) (Article \(art) \(norma))", cuerpo: cuerpo)
    }

    // MARK: Reiteración

    static func reiteracion(_ s: FichaSolicitud, remitente: FichaPerfil, hoy: Date) -> Carta {
        let en = s.idiomaCarta == "en"
        let uk = s.regimen == .ukGDPR
        let enviada = fecha(s.fechaEnvio ?? s.fechaCreacion, idioma: en ? "en" : "es")
        let firma = remitente.nombre.isEmpty ? (en ? "[Your name]" : "[Su nombre]") : remitente.nombre
        var cabecera = [fecha(hoy, idioma: en ? "en" : "es"), "", s.destinatarioNombre]
        if let d = s.destinatarioDireccion, !d.isEmpty { cabecera.append(d) }
        if en {
            let norma = uk ? "UK GDPR" : "GDPR"
            let autoridad = uk ? "the Information Commissioner's Office (ICO)" : "the competent supervisory authority"
            let plazo = uk ? "The one-month time limit has passed" : "The one-month time limit in Article 12(3) has passed"
            let cuerpo = """
            \(cabecera.joined(separator: "\n"))

            For the attention of the data controller or its data protection officer:

            On \(enviada) I sent you a request under Article \(s.derecho.articulo) of the \(norma) (my reference \(s.numeroRegistro)). \(plazo) and I have not received a reply.

            Please respond to that request within 14 days of this letter. I remind you that I have the right to lodge a complaint with \(autoridad) (Article 77).

            Yours faithfully,

            \(firma)
            """
            return Carta(asunto: "Reminder: request of \(enviada) (ref. \(s.numeroRegistro))", cuerpo: cuerpo)
        }
        let norma = uk ? "UK GDPR" : "RGPD"
        let autoridad = uk
            ? "la autoridad de control del Reino Unido (Information Commissioner's Office, ICO)"
            : "la autoridad de control competente (en España, la Agencia Española de Protección de Datos)"
        let plazo = uk ? "El plazo de un mes ha vencido" : "El plazo de un mes del artículo 12, apartado 3, ha vencido"
        let cuerpo = """
        \(cabecera.joined(separator: "\n"))

        A la atención del responsable del tratamiento o de su delegado de protección de datos:

        El \(enviada) les envié una solicitud conforme al artículo \(s.derecho.articulo) del \(norma) (mi referencia: \(s.numeroRegistro)). \(plazo) y no he recibido respuesta.

        Les pido que respondan a esa solicitud en un plazo de 14 días desde esta carta. Les recuerdo que tengo derecho a presentar una reclamación ante \(autoridad) (artículo 77).

        Atentamente,

        \(firma)
        """
        return Carta(asunto: "Reiteración de la solicitud del \(enviada) (ref. \(s.numeroRegistro))", cuerpo: cuerpo)
    }
}
