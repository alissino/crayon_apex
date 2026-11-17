CREATE OR REPLACE AND RESOLVE JAVA SOURCE NAMED "NFeSigner" AS
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import javax.xml.crypto.dsig.CanonicalizationMethod;
import javax.xml.crypto.dsig.DigestMethod;
import javax.xml.crypto.dsig.Reference;
import javax.xml.crypto.dsig.SignatureMethod;
import javax.xml.crypto.dsig.SignedInfo;
import javax.xml.crypto.dsig.Transform;
import javax.xml.crypto.dsig.XMLSignature;
import javax.xml.crypto.dsig.XMLSignatureFactory;
import javax.xml.crypto.dsig.dom.DOMSignContext;
import javax.xml.crypto.dsig.keyinfo.KeyInfo;
import javax.xml.crypto.dsig.keyinfo.KeyInfoFactory;
import javax.xml.crypto.dsig.keyinfo.X509Data;
import javax.xml.crypto.dsig.spec.C14NMethodParameterSpec;
import javax.xml.crypto.dsig.spec.TransformParameterSpec;
import javax.xml.parsers.DocumentBuilderFactory;
import javax.xml.transform.Transformer;
import javax.xml.transform.TransformerFactory;
import javax.xml.transform.dom.DOMSource;
import javax.xml.transform.stream.StreamResult;
import oracle.sql.BLOB;
import org.w3c.dom.Document;
import org.w3c.dom.Element;
import org.w3c.dom.NodeList;

public class NFeSigner {

    public static BLOB assinarNFe(BLOB xmlBlob, BLOB certBlob, String certPassword) throws Exception {
        if (xmlBlob == null || certBlob == null) {
            throw new IllegalArgumentException("XML e Certificado nao podem ser nulos.");
        }

        // 1. Carregar o Certificado Digital A1 do BLOB
        byte[] certBytes = certBlob.getBytes(1L, (int) certBlob.length());
        KeyStore keyStore = KeyStore.getInstance("PKCS12");
        try (InputStream certStream = new ByteArrayInputStream(certBytes)) {
            keyStore.load(certStream, certPassword.toCharArray());
        }

        String alias = "";
        java.util.Enumeration<String> aliases = keyStore.aliases();
        while (aliases.hasMoreElements()) {
            String currentAlias = aliases.nextElement();
            if (keyStore.isKeyEntry(currentAlias)) {
                alias = currentAlias;
                break;
            }
        }
        
        if (alias.isEmpty()) {
            throw new Exception("Nenhum alias valido encontrado no certificado.");
        }

        PrivateKey privateKey = (PrivateKey) keyStore.getKey(alias, certPassword.toCharArray());
        X509Certificate cert = (X509Certificate) keyStore.getCertificate(alias);

        // 2. Carregar o documento XML do BLOB
        byte[] xmlBytes = xmlBlob.getBytes(1L, (int) xmlBlob.length());
        DocumentBuilderFactory dbf = DocumentBuilderFactory.newInstance();
        dbf.setNamespaceAware(true);
        Document doc;
        try (InputStream xmlStream = new ByteArrayInputStream(xmlBytes)) {
            doc = dbf.newDocumentBuilder().parse(xmlStream);
        }

        // Encontrar a tag infNFe para referenciar na assinatura
        NodeList elements = doc.getElementsByTagName("infNFe");
        if (elements.getLength() == 0) {
            throw new Exception("Tag 'infNFe' nao encontrada no XML.");
        }
        Element infNFe = (Element) elements.item(0);
        String idAttribute = infNFe.getAttribute("Id");
        if (idAttribute == null || idAttribute.isEmpty()) {
            throw new Exception("Atributo 'Id' nao encontrado na tag infNFe.");
        }
        
        // Ajustar a URI para referenciar o ID da nota (#ID...)
        String uri = "#" + idAttribute;

        // 3. Configurar a estrutura de Assinatura XML (Padrão SEFAZ)
        XMLSignatureFactory fac = XMLSignatureFactory.getInstance("DOM");
        
        List<Transform> transformList = new ArrayList<>();
        transformList.add(fac.newTransform(Transform.ENVELOPED, (TransformParameterSpec) null));
        transformList.add(fac.newTransform("http://www.w3.org/2000/09/xmldsig#enveloped-signature", (TransformParameterSpec) null));
        transformList.add(fac.newTransform("http://w3.org", (TransformParameterSpec) null));

        Reference ref = fac.newReference(
            uri,
            fac.newDigestMethod(DigestMethod.SHA1, null),
            transformList,
            null,
            null
        );

        SignedInfo si = fac.newSignedInfo(
            fac.newCanonicalizationMethod(CanonicalizationMethod.INCLUSIVE, (C14NMethodParameterSpec) null),
            fac.newSignatureMethod(SignatureMethod.RSA_SHA1, null),
            Collections.singletonList(ref)
        );

        KeyInfoFactory kif = fac.getKeyInfoFactory();
        List<Object> x509Content = new ArrayList<>();
        x509Content.add(cert);
        X509Data xd = kif.newX509Data(x509Content);
        KeyInfo ki = kif.newKeyInfo(Collections.singletonList(xd));

        // Determinar onde a assinatura será inserda (dentro do elemento pai do infNFe, normalmente 'NFe')
        Element parentElement = (Element) infNFe.getParentNode();
        DOMSignContext dsc = new DOMSignContext(privateKey, parentElement);

        // Gerar a assinatura
        XMLSignature signature = fac.newXMLSignature(si, ki);
        signature.sign(dsc);

        // 4. Converter o XML assinado de volta para BLOB do Oracle
        ByteArrayOutputStream os = new ByteArrayOutputStream();
        TransformerFactory tf = TransformerFactory.newInstance();
        Transformer trans = tf.newTransformer();
        trans.transform(new DOMSource(doc), new StreamResult(os));

        byte[] outputBytes = os.toByteArray();
        
        // Criar um novo BLOB temporário no Oracle para retornar
        oracle.jdbc.OracleConnection conn = (oracle.jdbc.OracleConnection) java.sql.DriverManager.getConnection("jdbc:default:connection:");
        BLOB outBlob = BLOB.createTemporary(conn, true, BLOB.DURATION_SESSION);
        outBlob.setBytes(1L, outputBytes);
        
        return outBlob;
    }
}
/
