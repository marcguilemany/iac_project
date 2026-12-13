<?xml version="1.0" ?>
<!--
  Transformación XSLT para habilitar trustGuestRxFilters="yes" en todas las
  interfaces virtio de la VM (necesario para Multus CNI / Macvlan / IPVLAN).
-->
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
  <xsl:output omit-xml-declaration="yes" indent="yes"/>

  <xsl:template match="node()|@*">
    <xsl:copy>
      <xsl:apply-templates select="node()|@*"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="/domain/devices/interface">
    <xsl:copy>
      <xsl:attribute name="trustGuestRxFilters">yes</xsl:attribute>
      <xsl:apply-templates select="node()|@*"/>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
